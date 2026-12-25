public import HTTPTypes
import RoutingKit

// `String` counterparts of the `PathComponent` methods. A string literal defaults to `String`, so
// paths written as literals resolve to these and don't need RoutingKit to be imported.
//
// The variadic methods take the first component on its own, as a path of `String...` would make
// `get { ... }` ambiguous. The array methods are generic so that `[]` isn't ambiguous either.

extension RoutesBuilder {
    /// Registers a route for GET requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func get(
        _ first: String,
        _ rest: String...,
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.get, [first] + rest, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for GET requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func get(
        _ path: [some StringProtocol],
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.get, path, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for POST requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func post(
        _ first: String,
        _ rest: String...,
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.post, [first] + rest, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for POST requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func post(
        _ path: [some StringProtocol],
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.post, path, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for PATCH requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func patch(
        _ first: String,
        _ rest: String...,
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.patch, [first] + rest, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for PATCH requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func patch(
        _ path: [some StringProtocol],
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.patch, path, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for PUT requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func put(
        _ first: String,
        _ rest: String...,
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.put, [first] + rest, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for PUT requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func put(
        _ path: [some StringProtocol],
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.put, path, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for DELETE requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func delete(
        _ first: String,
        _ rest: String...,
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.delete, [first] + rest, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for DELETE requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func delete(
        _ path: [some StringProtocol],
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.delete, path, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for QUERY requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func query(
        _ first: String,
        _ rest: String...,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.query, [first] + rest, use: closure)
    }

    /// Registers a route for QUERY requests to the given path, see ``on(_:_:_:maxBodySize:routeDescription:use:)``.
    @discardableResult
    public func query(
        _ path: [some StringProtocol],
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(.query, path, use: closure)
    }

    /// Adds the closure to the given path for all HTTP methods
    /// besides custom ones, so GET, POST, PUT, PATCH, DELETE, QUERY, HEAD, OPTIONS.
    @discardableResult
    public func all(
        _ first: String,
        _ rest: String...,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> [Route] {
        self.all([first] + rest, use: closure)
    }

    /// Adds the closure to the given path for all HTTP methods
    /// besides custom ones, so GET, POST, PUT, PATCH, DELETE, QUERY, HEAD, OPTIONS.
    @discardableResult
    public func all(
        _ path: [some StringProtocol],
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> [Route] {
        self.all(pathComponents(path), use: closure)
    }

    /// Registers a route for the given method and path.
    ///
    ///     // Matches "/users/1", with "1" as the parameter "id".
    ///     app.on(.get, "users", ":id") { req in ... }
    ///     // Matches everything below "/files".
    ///     app.on(.get, "files", "**") { req in ... }
    ///
    /// - Parameters:
    ///   - method: The HTTP method the route responds to.
    ///   - first: The first path component. Components are matched as written, except for parameters such as
    ///     `:id` or `:{id}.json`, `*` for any single component, and `**` for all remaining components.
    ///   - rest: The path components after the first.
    ///   - maxBodySize: The largest request body the route accepts, or `nil` for the default.
    ///   - routeDescription: What the route does.
    ///   - closure: The handler for matching requests.
    @discardableResult
    public func on(
        _ method: HTTPRequest.Method,
        _ first: String,
        _ rest: String...,
        maxBodySize: ByteCount? = nil,
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(method, [first] + rest, maxBodySize: maxBodySize, routeDescription: routeDescription, use: closure)
    }

    /// Registers a route for the given method and path.
    ///
    ///     // Matches "/users/1", with "1" as the parameter "id".
    ///     app.on(.get, ["users", ":id"]) { req in ... }
    ///     // Matches everything below "/files".
    ///     app.on(.get, ["files", "**"]) { req in ... }
    ///
    /// - Parameters:
    ///   - method: The HTTP method the route responds to.
    ///   - path: The path components. Components are matched as written, except for parameters such as
    ///     `:id` or `:{id}.json`, `*` for any single component, and `**` for all remaining components.
    ///   - maxBodySize: The largest request body the route accepts, or `nil` for the default.
    ///   - routeDescription: What the route does.
    ///   - closure: The handler for matching requests.
    @discardableResult
    public func on(
        _ method: HTTPRequest.Method,
        _ path: [some StringProtocol],
        maxBodySize: ByteCount? = nil,
        routeDescription: String? = nil,
        use closure: @Sendable @escaping (Request) async throws -> some ResponseEncodable
    ) -> Route {
        self.on(method, pathComponents(path), maxBodySize: maxBodySize, routeDescription: routeDescription, use: closure)
    }

    /// Creates a new `RoutesBuilder` that prepends the given path to every route added to it.
    ///
    ///     let users = app.grouped("users")
    ///     // Adds the route "/users/profile".
    ///     users.get("profile") { ... }
    public func grouped(_ first: String, _ rest: String...) -> any RoutesBuilder {
        self.grouped([first] + rest)
    }

    /// Creates a new `RoutesBuilder` that prepends the given path to every route added to it.
    ///
    ///     let users = app.grouped(["users"])
    ///     // Adds the route "/users/profile".
    ///     users.get("profile") { ... }
    public func grouped(_ path: [some StringProtocol]) -> any RoutesBuilder {
        self.grouped(pathComponents(path))
    }

    /// Configures routes that all have the given path prepended to them.
    ///
    ///     app.group("users") { users in
    ///         // Adds the route "/users/profile".
    ///         users.get("profile") { ... }
    ///     }
    public func group(_ first: String, _ rest: String..., configure: (any RoutesBuilder) throws -> Void) rethrows {
        try self.group([first] + rest, configure: configure)
    }

    /// Configures routes that all have the given path prepended to them.
    ///
    ///     app.group(["users"]) { users in
    ///         // Adds the route "/users/profile".
    ///         users.get("profile") { ... }
    ///     }
    public func group(_ path: [some StringProtocol], configure: (any RoutesBuilder) throws -> Void) rethrows {
        try self.group(pathComponents(path), configure: configure)
    }
}

private func pathComponents(_ path: [some StringProtocol]) -> [PathComponent] {
    path.map { PathComponent(stringLiteral: String($0)) }
}
