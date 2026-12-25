import HTTPTypes
import Testing
import Vapor
import VaporTesting

// This file must not import RoutingKit: with `MemberImportVisibility` enabled it only compiles if
// string paths work with nothing but Vapor imported.
@Suite("Route String Path Tests", .bug("https://github.com/vapor/vapor/issues/3657"))
struct RouteStringPathTests {
    @Test("String paths are routed")
    func stringPathsAreRouted() async throws {
        try await withApp { app in
            app.get { _ in "root" }
            app.get("users") { _ in "users" }
            app.get("users", ":id") { req in try "user " + req.parameters.require("id") }
            app.get("reports", ":{name}.json") { req in try "report " + req.parameters.require("name") }
            app.get("any", "*", "end") { _ in "anything" }
            app.get("files", "**") { req in "file " + req.url.path }
            app.get(["array", ":id"]) { req in try "array " + req.parameters.require("id") }
            app.group("group", ":group") { group in
                group.grouped("nested").get(":id") { req in
                    try req.parameters.require("group") + " " + req.parameters.require("id")
                }
            }

            try await app.testing { client in
                let responses: [(URI, String)] = [
                    ("/", "root"),
                    ("/users", "users"),
                    ("/users/1", "user 1"),
                    ("/reports/december.json", "report december"),
                    ("/any/thing/end", "anything"),
                    ("/files/a/b.txt", "file /files/a/b.txt"),
                    ("/array/2", "array 2"),
                    ("/group/a/nested/3", "a 3"),
                ]
                for (path, expected) in responses {
                    let res = try await client.get(path)
                    #expect(res.status == .ok)
                    #expect(try await res.body.requireString() == expected)
                }

                let missing = try await client.get("/any/thing")
                #expect(missing.status == .notFound)
            }
        }
    }

    @Test("Every routing method accepts string paths")
    func everyMethodAcceptsStringPaths() async throws {
        try await withApp { app in
            let id = 1
            let path = ["array", ":id"]
            let methods = ["GET", "POST", "PATCH", "PUT", "DELETE", "QUERY"]
            let allMethods = ["GET", "POST", "PUT", "PATCH", "DELETE", "QUERY", "HEAD", "OPTIONS"]

            app.get("a", ":b", "item-\(id)", routeDescription: "described") { _ in "" }
            app.post("a", ":b", "item-\(id)", routeDescription: "described") { _ in "" }
            app.patch("a", ":b", "item-\(id)", routeDescription: "described") { _ in "" }
            app.put("a", ":b", "item-\(id)", routeDescription: "described") { _ in "" }
            app.delete("a", ":b", "item-\(id)", routeDescription: "described") { _ in "" }
            app.query("a", ":b", "item-\(id)") { _ in "" }
            #expect(app.routes.all.map(\.description) == methods.map { "\($0) /a/:b/item-1" })
            #expect(app.routes.all.map(\.routeDescription) == Array(repeating: "described", count: 5) + [nil])

            app.routes.all = []
            app.get(path, routeDescription: "described") { _ in "" }
            app.post(path, routeDescription: "described") { _ in "" }
            app.patch(path, routeDescription: "described") { _ in "" }
            app.put(path, routeDescription: "described") { _ in "" }
            app.delete(path, routeDescription: "described") { _ in "" }
            app.query(path) { _ in "" }
            #expect(app.routes.all.map(\.description) == methods.map { "\($0) /array/:id" })
            #expect(app.routes.all.map(\.routeDescription) == Array(repeating: "described", count: 5) + [nil])

            app.routes.all = []
            app.all("a", ":b") { _ in "" }
            #expect(app.routes.all.map(\.description) == allMethods.map { "\($0) /a/:b" })

            app.routes.all = []
            app.all(path) { _ in "" }
            #expect(app.routes.all.map(\.description) == allMethods.map { "\($0) /array/:id" })

            app.routes.all = []
            app.group("a", ":b") { $0.on(.get, "c", "**") { _ in "" } }
            app.group(path) { $0.on(.get, ["c", "**"]) { _ in "" } }
            app.grouped("a", ":b").on(.get, "c") { _ in "" }
            app.grouped(path).on(.get, "c") { _ in "" }
            #expect(
                app.routes.all.map(\.description) == [
                    "GET /a/:b/c/**", "GET /array/:id/c/**", "GET /a/:b/c", "GET /array/:id/c",
                ])
        }
    }

    @Test("String paths respect maxBodySize")
    func stringPathsRespectMaxBodySize() async throws {
        try await withApp { app in
            app.on(.post, "variadic", maxBodySize: 4) { req in
                _ = try await req.body.collect()
                return HTTPResponse.Status.ok
            }
            app.on(.post, ["array"], maxBodySize: 4) { req in
                _ = try await req.body.collect()
                return HTTPResponse.Status.ok
            }

            // In memory the body arrives already collected, which the limit does not apply to.
            try await app.testing(.running) { client in
                for path: URI in ["/variadic", "/array"] {
                    let allowed = try await client.post(path) { $0.body = .init(string: "1234") }
                    #expect(allowed.status == .ok)
                    let rejected = try await client.post(path) { $0.body = .init(string: "12345") }
                    #expect(rejected.status == .contentTooLarge)
                }
            }
        }
    }
}
