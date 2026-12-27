// Foundation seam: the iOS 16 locale component types on top of iOS 15.6's Locale.
// Identifiers follow swift-foundation's FoundationEssentials/Locale definitions. ICU is not
// called: identifiers are kept as BCP 47 strings and split for languageCode/script.
import Foundation

extension Locale {
    public struct LanguageCode: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.lowercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct Script: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.capitalized }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct Region: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.uppercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct Collation: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.lowercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct Currency: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.lowercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct NumberingSystem: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.lowercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public enum Weekday: String, Codable, Hashable, Sendable {
        case sunday = "sun"
        case monday = "mon"
        case tuesday = "tue"
        case wednesday = "wed"
        case thursday = "thu"
        case friday = "fri"
        case saturday = "sat"
    }

    public struct MeasurementSystem: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.lowercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct Subdivision: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.lowercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }

    public struct Variant: Hashable, Codable, Sendable, ExpressibleByStringLiteral {
        private var _identifier: String

        public init(_ identifier: String) { _identifier = identifier }
        public init(stringLiteral value: String) { _identifier = value }

        public var identifier: String {
            get { _identifier }
            set { _identifier = newValue }
        }

        private var normalized: String { _identifier.lowercased() }
        public func hash(into hasher: inout Hasher) { hasher.combine(normalized) }
        public static func == (lhs: Self, rhs: Self) -> Bool { lhs.normalized == rhs.normalized }

        public init(from decoder: any Decoder) throws {
            _identifier = try decoder.singleValueContainer().decode(String.self)
        }
        public func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(_identifier)
        }
    }
}

extension Locale.EncoreFoundationSeam::LanguageCode {
    public static let unidentified = Self("und")
    public static let uncoded = Self("mis")
    public static let multiple = Self("mul")
    public static let unavailable = Self("zxx")
}

extension Locale.EncoreFoundationSeam::Script {
    public static let unknown = Self("Zzzz")
}

extension Locale.EncoreFoundationSeam::Region {
    public static let unknown = Self("ZZ")
}

extension Locale.EncoreFoundationSeam::Collation {
    public static let searchRules = Self("search")
    public static let standard = Self("standard")
}

extension Locale.EncoreFoundationSeam::MeasurementSystem {
    public static let metric = Self("metric")
    public static let us = Self("ussystem")
    public static let uk = Self("uksystem")
}

extension Locale.EncoreFoundationSeam::Variant {
    public static let posix = Self("posix")
}

extension Locale {
    public struct Language: Hashable, Codable, Sendable {
        private var _identifier: String

        public init(identifier: String) { _identifier = identifier }
        public init(languageCode: Locale.EncoreFoundationSeam::LanguageCode? = nil,
                    script: Locale.EncoreFoundationSeam::Script? = nil,
                    region: Locale.EncoreFoundationSeam::Region? = nil) {
            var result = languageCode?.identifier ?? ""
            if let script, !script.identifier.isEmpty {
                result += (result.isEmpty ? "" : "-") + script.identifier
            }
            if let region, !region.identifier.isEmpty {
                result += (result.isEmpty ? "" : "-") + region.identifier
            }
            _identifier = result
        }

        private var parts: [String] {
            _identifier.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
        }

        public var languageCode: Locale.EncoreFoundationSeam::LanguageCode? {
            guard let first = parts.first, !first.isEmpty else { return nil }
            return .init(first.lowercased())
        }

        public var script: Locale.EncoreFoundationSeam::Script? {
            guard let found = parts.dropFirst().first(where: { part in
                part.count == 4 && part.allSatisfy(\.isLetter)
            }) else { return nil }
            return .init(found.capitalized)
        }

        public var maximalIdentifier: String {
            _identifier.replacingOccurrences(of: "_", with: "-")
        }

        public var minimalIdentifier: String {
            maximalIdentifier
        }
    }
}

extension Locale.EncoreFoundationSeam::Language {
    public var region: Locale.EncoreFoundationSeam::Region? {
        parts.dropFirst().first { part in
            (part.count == 2 && part.allSatisfy(\.isLetter))
                || (part.count == 3 && part.allSatisfy(\.isNumber))
        }.map { .init($0.uppercased()) }
    }
}
