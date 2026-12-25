import HTTPTypes
import Logging
public import RoutingKit

extension Parameters {
    /// Grabs the named parameter from the parameter bag.
    /// If the parameter does not exist, `Abort(.internalServerError)` is thrown.
    /// If the parameter value cannot be converted to `String`, `Abort(.unprocessableContent)` is thrown.
    ///
    /// - parameters:
    ///     - name: The name of the parameter.
    public func require(_ name: String) throws -> String {
        try self.require(name, as: String.self)
    }

    /// Grabs the named parameter from the parameter bag, casting it to a `LosslessStringConvertible` type.
    /// If the parameter does not exist, `Abort(.internalServerError)` is thrown.
    /// If the parameter value cannot be converted to the required type, `Abort(.unprocessableContent)` is thrown.
    ///
    /// - parameters:
    ///     - name: The name of the parameter.
    ///     - type: The required parameter value type.
    public func require<T>(_ name: String, as type: T.Type = T.self) throws -> T
    where T: LosslessStringConvertible {
        try self.require(name, converting: T.init)
    }

    // Disfavored because types such as `Int` conform to both protocols, which would make the call ambiguous.
    /// Grabs the named parameter from the parameter bag, casting it to a ``StringParameterConvertible`` type.
    /// If the parameter does not exist, `Abort(.internalServerError)` is thrown.
    /// If the parameter value cannot be converted to the required type, `Abort(.unprocessableContent)` is thrown.
    ///
    /// - parameters:
    ///     - name: The name of the parameter.
    ///     - type: The required parameter value type.
    @_disfavoredOverload
    public func require<T>(_ name: String, as type: T.Type = T.self) throws -> T
    where T: StringParameterConvertible {
        try self.require(name, converting: T.fromStringParameter)
    }

    // Disfavored for the same reason as `require`, here against RoutingKit's `LosslessStringConvertible` overload.
    /// Grabs the named parameter from the parameter bag, casting it to a ``StringParameterConvertible`` type.
    ///
    /// - parameters:
    ///     - name: The name of the parameter.
    ///     - type: The type to cast the parameter value to.
    /// - returns: The value of the parameter, or `nil` if it does not exist or cannot be converted.
    @_disfavoredOverload
    public func get<T>(_ name: String, as type: T.Type = T.self) -> T?
    where T: StringParameterConvertible {
        self.get(name).flatMap(T.fromStringParameter)
    }

    private func require<T>(_ name: String, converting convert: (String) -> T?) throws -> T {
        guard let stringValue: String = get(name) else {
            self.logger.debug("The parameter does not exist", metadata: ["parameter": "\(name)"])
            throw Abort(.internalServerError, reason: "The parameter provided does not exist")
        }

        guard let value = convert(stringValue) else {
            self.logger.debug(
                "The parameter could not be converted to the required type",
                metadata: ["parameter": "\(name)", "value": "\(stringValue)", "type": "\(T.Type.self)"])
            throw Abort(.unprocessableContent, reason: "The parameter value could not be converted to the required type")
        }

        return value
    }
}
