import XCTVapor
import Vapor
import XCTest
import WebSocketKit
import NIOCore
import NIOPosix

final class AsyncWebSocketTests: XCTestCase {
    var app: Application!
    
    override func setUp() async throws {
        let test = Environment(name: "testing", arguments: ["vapor"])
        app = try await Application.make(test)
    }
    
    override func tearDown() async throws {
        try await app.asyncShutdown()
    }
    
    func testWebSocketClient() async throws {
        let server = try await Application.make(.testing)

        server.http.server.configuration.port = 0

        server.webSocket("echo") { req, ws in
            ws.onText { ws.send($1) }
        }
        server.environment.arguments = ["serve"]
        try await server.startup()

        guard let localAddress = server.http.server.shared.localAddress, let port = localAddress.port else {
            XCTFail("couldn't get port from \(server.http.server.shared.localAddress.debugDescription)")
            return
        }

        let elg = MultiThreadedEventLoopGroup(numberOfThreads: 1)

        let promise = elg.next().makePromise(of: String.self)
        try await WebSocket.connect(
            to: "ws://localhost:\(port)/echo",
            on: elg.next()
        ) { ws in
            ws.send("Hello, world!")
            ws.onText { ws, text in
                promise.succeed(text)
                ws.close().cascadeFailure(to: promise)
            }
        }

        let string = try await promise.futureResult.get()
        XCTAssertEqual(string, "Hello, world!")
        
        try await server.asyncShutdown()
    }


    // https://github.com/vapor/vapor/issues/1997
    func testWebSocket404() async throws {
        app.http.server.configuration.port = 0

        app.webSocket("bar") { req, ws in
            ws.close(promise: nil)
        }

        app.environment.arguments = ["serve"]

        try await app.startup()
        
        XCTAssertNotNil(app.http.server.shared.localAddress)
        guard let localAddress = app.http.server.shared.localAddress,
              let port = localAddress.port else {
            XCTFail("couldn't get ip/port from \(app.http.server.shared.localAddress.debugDescription)")
            return
        }

        do {
            try await WebSocket.connect(
                to: "ws://localhost:\(port)/foo",
                on: app.eventLoopGroup.next()
            ) { _ in  }
            XCTFail("should have failed")
        } catch {
            // pass
        }
    }

    // https://github.com/vapor/vapor/issues/2009
    func testWebSocketServer() async throws {
        app.webSocket("foo") { req, ws in
            ws.send("foo")
            ws.close(promise: nil)
        }
        app.http.server.configuration.port = 0
        app.environment.arguments = ["serve"]

        try await app.startup()
        
        XCTAssertNotNil(app.http.server.shared.localAddress)
        guard let localAddress = app.http.server.shared.localAddress,
              let port = localAddress.port else {
            XCTFail("couldn't get ip/port from \(app.http.server.shared.localAddress.debugDescription)")
            return
        }
        
        let promise = app.eventLoopGroup.next().makePromise(of: String.self)
        WebSocket.connect(
            to: "ws://localhost:\(port)/foo",
            on: app.eventLoopGroup.next()
        ) { ws in
            // do nothing
            ws.onText { ws, string in
                promise.succeed(string)
            }
        }.cascadeFailure(to: promise)

        let string = try await promise.futureResult.get()
        XCTAssertEqual(string, "foo")
    }

    func testManualUpgradeToWebSocket() async throws {
        app.http.server.configuration.port = 0

        app.get("foo") { req in
            return req.webSocket { req, ws in
                ws.send("foo")
                ws.close(promise: nil)
            }
        }

        app.environment.arguments = ["serve"]

        try await app.startup()
        
        XCTAssertNotNil(app.http.server.shared.localAddress)
        guard let localAddress = app.http.server.shared.localAddress,
              let port = localAddress.port else {
            XCTFail("couldn't get ip/port from \(app.http.server.shared.localAddress.debugDescription)")
            return
        }
        
        let promise = app.eventLoopGroup.next().makePromise(of: String.self)
        WebSocket.connect(
            to: "ws://localhost:\(port)/foo",
            on: app.eventLoopGroup.next()
        ) { ws in
            ws.onText { ws, string in
                promise.succeed(string)
            }
        }.cascadeFailure(to: promise)

        let string = try await promise.futureResult.get()

        XCTAssertEqual(string, "foo")
    }

    // MARK: Refused upgrades

    func testShouldUpgradeThrowingAbortReturnsErrorResponse() async throws {
        app.webSocket("foo", shouldUpgrade: { _ in
            throw Abort(.unauthorized, headers: ["WWW-Authenticate": "Bearer"], reason: "Missing token")
        }, onUpgrade: { _, _ in
            XCTFail("should not upgrade")
        })
        let port = try await self.startApp()

        let response = try await self.sendUpgradeRequest(to: "/foo", port: port)
        XCTAssertTrue(response.hasPrefix("HTTP/1.1 401 Unauthorized\r\n"), response)
        XCTAssertContains(response, "WWW-Authenticate: Bearer\r\n")
        XCTAssertContains(response, "connection: close\r\n")
        XCTAssertFalse(response.contains("keep-alive"), response)
        XCTAssertContains(response, "Missing token")
        XCTAssertEqual(response.components(separatedBy: "HTTP/1.1 ").count, 2, response)
    }

    func testShouldUpgradeThrowingGenericErrorReturnsInternalServerError() async throws {
        struct UpgradeCheckFailed: Error {}

        app.webSocket("foo", shouldUpgrade: { _ in
            throw UpgradeCheckFailed()
        }, onUpgrade: { _, _ in
            XCTFail("should not upgrade")
        })
        let port = try await self.startApp()

        let response = try await self.sendUpgradeRequest(to: "/foo", port: port)
        XCTAssertTrue(response.hasPrefix("HTTP/1.1 500 Internal Server Error\r\n"), response)
        XCTAssertContains(response, "connection: close\r\n")
        XCTAssertContains(response, app.environment.isRelease ? "Something went wrong." : "UpgradeCheckFailed")
    }

    func testShouldUpgradeReturningNilReturnsForbidden() async throws {
        app.webSocket("foo", shouldUpgrade: { _ in nil }, onUpgrade: { _, _ in
            XCTFail("should not upgrade")
        })
        let port = try await self.startApp()

        let response = try await self.sendUpgradeRequest(to: "/foo", port: port)
        XCTAssertTrue(response.hasPrefix("HTTP/1.1 403 Forbidden\r\n"), response)
        XCTAssertContains(response, "connection: close\r\n")
    }

    func testInvalidWebSocketHandshakeReturnsBadRequest() async throws {
        app.webSocket("foo") { _, _ in
            XCTFail("should not upgrade")
        }
        let port = try await self.startApp()

        // No `Sec-WebSocket-Key`.
        let response = try await self.sendUpgradeRequest(to: "/foo", port: port, headers: ["Sec-WebSocket-Version: 13"])
        XCTAssertTrue(response.hasPrefix("HTTP/1.1 400 Bad Request\r\n"), response)
        XCTAssertContains(response, "connection: close\r\n")
    }

    func testRefusedManualUpgradeReturnsErrorResponse() async throws {
        app.get("foo") { req in
            req.webSocket(shouldUpgrade: { _ in
                throw Abort(.unauthorized)
            }, onUpgrade: { _, _ in
                XCTFail("should not upgrade")
            })
        }
        let port = try await self.startApp()

        let response = try await self.sendUpgradeRequest(to: "/foo", port: port)
        XCTAssertTrue(response.hasPrefix("HTTP/1.1 401 Unauthorized\r\n"), response)
    }

    func testRefusedUpgradeFromAnotherEventLoopReturnsErrorResponse() async throws {
        let otherGroup = MultiThreadedEventLoopGroup(numberOfThreads: 1)
        app.get("foo") { req in
            let refuse: @Sendable (Request) -> EventLoopFuture<HTTPHeaders?> = { _ in
                otherGroup.next().makeFailedFuture(Abort(.unauthorized))
            }
            return req.webSocket(shouldUpgrade: refuse, onUpgrade: { _, _ in
                XCTFail("should not upgrade")
            })
        }
        let port = try await self.startApp()

        let response = try await self.sendUpgradeRequest(to: "/foo", port: port)
        XCTAssertTrue(response.hasPrefix("HTTP/1.1 401 Unauthorized\r\n"), response)
        try await otherGroup.shutdownGracefully()
    }

    func testRefusedUpgradeUsesConfiguredErrorMiddleware() async throws {
        app.middleware = .init()
        app.middleware.use(ErrorMiddleware { _, error in
            Response(status: .imATeapot, body: .init(string: "custom: \(error)"))
        })
        app.webSocket("foo", shouldUpgrade: { _ in throw Abort(.unauthorized) }, onUpgrade: { _, _ in })
        let port = try await self.startApp()

        let response = try await self.sendUpgradeRequest(to: "/foo", port: port)
        XCTAssertTrue(response.hasPrefix("HTTP/1.1 418 I'm a teapot\r\n"), response)
        XCTAssertContains(response, "custom: Abort.401: Unauthorized")
    }

    func testRefusedUpgradeDoesNotHandlePipelinedRequests() async throws {
        app.webSocket("foo", shouldUpgrade: { _ in
            // Leave time for the second request to arrive while the upgrade is pending.
            try await Task.sleep(nanoseconds: 200_000_000)
            return nil
        }, onUpgrade: { _, _ in })
        app.get("bar") { _ -> String in
            XCTFail("should not handle requests after a refused upgrade")
            return "bar"
        }
        let port = try await self.startApp()

        let next = "GET /bar HTTP/1.1\r\nHost: localhost\r\n\r\n"
        for delay in [UInt64(0), 50_000_000] {
            let response = try await self.sendUpgradeRequest(to: "/foo", port: port, followedBy: next, after: delay)
            XCTAssertTrue(response.hasPrefix("HTTP/1.1 403 Forbidden\r\n"), response)
            XCTAssertEqual(response.components(separatedBy: "HTTP/1.1 ").count, 2, response)
        }
    }

    func testWebSocketClientReceivesRefusalStatus() async throws {
        app.webSocket("foo", shouldUpgrade: { req in
            guard req.headers.bearerAuthorization?.token == "secret" else {
                throw Abort(.unauthorized)
            }
            return [:]
        }, onUpgrade: { _, ws in
            ws.send("foo")
            ws.close(promise: nil)
        })
        let port = try await self.startApp()

        let refused = app.eventLoopGroup.next().makePromise(of: Void.self)
        WebSocket.connect(to: "ws://localhost:\(port)/foo", on: app.eventLoopGroup.next()) { _ in }.cascade(to: refused)
        // The client waits forever if the server closes the connection without responding.
        let timeout = app.eventLoopGroup.next().scheduleTask(in: .seconds(5)) {
            refused.fail(ChannelError.connectTimeout(.seconds(5)))
        }
        defer { timeout.cancel() }
        do {
            try await refused.futureResult.get()
            XCTFail("should have failed")
        } catch WebSocketClient.Error.invalidResponseStatus(let head) {
            XCTAssertEqual(head.status, .unauthorized)
        }

        // The server still accepts upgrades after refusing one.
        let promise = app.eventLoopGroup.next().makePromise(of: String.self)
        WebSocket.connect(
            to: "ws://localhost:\(port)/foo",
            headers: ["Authorization": "Bearer secret"],
            on: app.eventLoopGroup.next()
        ) { ws in
            ws.onText { _, string in
                promise.succeed(string)
            }
        }.cascadeFailure(to: promise)
        let string = try await promise.futureResult.get()
        XCTAssertEqual(string, "foo")
    }

    /// Starts `app` on a random port and returns the port.
    private func startApp() async throws -> Int {
        app.http.server.configuration.hostname = "127.0.0.1"
        app.http.server.configuration.port = 0
        app.environment.arguments = ["serve"]
        try await app.startup()
        return try XCTUnwrap(app.http.server.shared.localAddress?.port)
    }

    /// Sends a WebSocket upgrade request over a plain TCP connection and returns everything the server sends
    /// until it closes the connection.
    private func sendUpgradeRequest(
        to path: String,
        port: Int,
        headers: [String] = ["Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==", "Sec-WebSocket-Version: 13"],
        followedBy next: String? = nil,
        after delay: UInt64 = 0
    ) async throws -> String {
        let request = (["GET \(path) HTTP/1.1", "Host: localhost", "Connection: Upgrade", "Upgrade: websocket"] + headers)
            .joined(separator: "\r\n") + "\r\n\r\n"

        let client = try await ClientBootstrap(group: app.eventLoopGroup)
            .connect(host: "127.0.0.1", port: port) { channel in
                channel.eventLoop.makeCompletedFuture {
                    try NIOAsyncChannel<ByteBuffer, ByteBuffer>(wrappingChannelSynchronously: channel)
                }
            }
        let timeout = client.channel.eventLoop.scheduleTask(in: .seconds(5)) {
            XCTFail("server did not close the connection")
            client.channel.close(promise: nil)
        }
        defer { timeout.cancel() }

        return try await client.executeThenClose { inbound, outbound in
            if let next, delay == 0 {
                try await outbound.write(ByteBuffer(string: request + next))
            } else {
                try await outbound.write(ByteBuffer(string: request))
                if let next {
                    try await Task.sleep(nanoseconds: delay)
                    try await outbound.write(ByteBuffer(string: next))
                }
            }
            var response = ByteBuffer()
            for try await var chunk in inbound {
                response.writeBuffer(&chunk)
            }
            return String(buffer: response)
        }
    }
}
