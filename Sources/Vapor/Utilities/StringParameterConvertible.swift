#if canImport(FoundationEssentials)
public import FoundationEssentials
#else
public import Foundation
#endif

/// A type that Vapor can convert to and from a single string, such as a path parameter or a session ID.
///
/// Vapor conforms `UUID` and the common standard library types. Conform your own types to use them in the
/// same places. A type that already conforms to `LosslessStringConvertible` only needs to declare the conformance:
///
/// ```swift
/// extension Slug: StringParameterConvertible {}
/// ```
public protocol StringParameterConvertible {
    // Not an initializer, because another `String` initializer on `Int` makes `string.flatMap(Int.init)` ambiguous.
    /// Creates a value from its string form, or returns `nil` if the string is not valid for this type.
    static func fromStringParameter(_ string: String) -> Self?

    /// The string form of this value. Passing it to ``fromStringParameter(_:)`` must recreate the value.
    var stringParameter: String { get }
}

extension StringParameterConvertible where Self: LosslessStringConvertible {
    public static func fromStringParameter(_ string: String) -> Self? {
        Self(string)
    }

    public var stringParameter: String {
        self.description
    }
}

extension String: StringParameterConvertible {}

extension Int: StringParameterConvertible {}
extension Int8: StringParameterConvertible {}
extension Int16: StringParameterConvertible {}
extension Int32: StringParameterConvertible {}
extension Int64: StringParameterConvertible {}
extension UInt: StringParameterConvertible {}
extension UInt8: StringParameterConvertible {}
extension UInt16: StringParameterConvertible {}
extension UInt32: StringParameterConvertible {}
extension UInt64: StringParameterConvertible {}

extension Bool: StringParameterConvertible {}

extension Double: StringParameterConvertible {}
extension Float: StringParameterConvertible {}

extension UUID: StringParameterConvertible {
    public static func fromStringParameter(_ string: String) -> UUID? {
        UUID(uuidString: string)
    }

    public var stringParameter: String {
        self.uuidString
    }
}
