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

extension Locale {
    public var language: Locale.EncoreFoundationSeam::Language {
        let base = String(identifier.split(separator: "@", maxSplits: 1).first ?? "")
        return Locale.EncoreFoundationSeam::Language(identifier: base.replacingOccurrences(of: "_", with: "-"))
    }

    public var region: Locale.EncoreFoundationSeam::Region? {
        language.region
    }

    public var currency: Locale.EncoreFoundationSeam::Currency? {
        guard let range = identifier.range(of: "@currency=") else { return nil }
        let code = identifier[range.upperBound...].prefix { $0 != ";" && $0 != "@" }
        return code.isEmpty ? nil : Locale.EncoreFoundationSeam::Currency(String(code))
    }

    public var measurementSystem: Locale.EncoreFoundationSeam::MeasurementSystem {
        switch region?.identifier {
        case "US", "LR", "MM": return .us
        case "GB": return .uk
        default: return .metric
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
            if let found = parts.dropFirst().first(where: { part in
                part.count == 4 && part.allSatisfy(\.isLetter)
            }) {
                return .init(found.capitalized)
            }
            guard let found = maximalIdentifier
                .split(whereSeparator: { $0 == "-" || $0 == "_" })
                .first(where: { $0.count == 4 && $0.allSatisfy(\.isLetter) }) else { return nil }
            return .init(String(found).capitalized)
        }

        private var icuIdentifier: String {
            guard let language = parts.first, !language.isEmpty else { return "" }
            var result = language.lowercased()
            if let found = parts.dropFirst().first(where: { part in
                part.count == 4 && part.allSatisfy(\.isLetter)
            }) {
                result += "-" + found.capitalized
            }
            if let found = parts.dropFirst().first(where: { part in
                (part.count == 2 && part.allSatisfy(\.isLetter))
                    || (part.count == 3 && part.allSatisfy(\.isNumber))
            }) {
                result += "_" + found.uppercased()
            }
            return result
        }

        public var maximalIdentifier: String {
            let identifier = icuIdentifier
            guard !identifier.isEmpty else { return identifier }
            guard let maximized = _encoreICUTransform(identifier, encore_uloc_addLikelySubtags),
                  let tag = _encoreICULanguageTag(maximized) else { return identifier }
            return tag
        }

        public var minimalIdentifier: String {
            let identifier = icuIdentifier
            guard !identifier.isEmpty else { return identifier }
            guard let minimized = _encoreICUTransform(identifier, encore_uloc_minimizeSubtags),
                  let tag = _encoreICULanguageTag(minimized) else { return identifier }
            return tag
        }
    }
}

@_silgen_name("uloc_addLikelySubtags")
private func encore_uloc_addLikelySubtags(
    _ localeID: UnsafePointer<CChar>, _ out: UnsafeMutablePointer<CChar>,
    _ capacity: Int32, _ status: UnsafeMutablePointer<Int32>
) -> Int32

@_silgen_name("uloc_minimizeSubtags")
private func encore_uloc_minimizeSubtags(
    _ localeID: UnsafePointer<CChar>, _ out: UnsafeMutablePointer<CChar>,
    _ capacity: Int32, _ status: UnsafeMutablePointer<Int32>
) -> Int32

@_silgen_name("uloc_toLanguageTag")
private func encore_uloc_toLanguageTag(
    _ localeID: UnsafePointer<CChar>, _ out: UnsafeMutablePointer<CChar>,
    _ capacity: Int32, _ strict: Int8, _ status: UnsafeMutablePointer<Int32>
) -> Int32

private func _encoreICUTransform(
    _ input: String,
    _ call: (UnsafePointer<CChar>, UnsafeMutablePointer<CChar>, Int32, UnsafeMutablePointer<Int32>) -> Int32
) -> String? {
    var capacity: Int32 = 256
    for _ in 0..<2 {
        let outcome = withUnsafeTemporaryAllocation(of: CChar.self, capacity: Int(capacity) + 1) { buffer -> (String?, Int32) in
            var status: Int32 = 0
            let length = input.withCString { call($0, buffer.baseAddress!, capacity, &status) }
            guard status <= 0, length > 0, length <= capacity else { return (nil, length) }
            buffer[Int(length)] = 0
            return (String(cString: buffer.baseAddress!), length)
        }
        if let value = outcome.0 { return value }
        guard outcome.1 > capacity, outcome.1 < 4096 else { return nil }
        capacity = outcome.1 + 1
    }
    return nil
}

private func _encoreICULanguageTag(_ identifier: String) -> String? {
    _encoreICUTransform(identifier) { input, out, capacity, status in
        encore_uloc_toLanguageTag(input, out, capacity, 0, status)
    }
}

extension Locale.EncoreFoundationSeam::Language {
    public var characterDirection: NSLocale.LanguageDirection {
        NSLocale.characterDirection(forLanguage: _identifier)
    }

    public var region: Locale.EncoreFoundationSeam::Region? {
        parts.dropFirst().first { part in
            (part.count == 2 && part.allSatisfy(\.isLetter))
                || (part.count == 3 && part.allSatisfy(\.isNumber))
        }.map { .init($0.uppercased()) }
    }
}
