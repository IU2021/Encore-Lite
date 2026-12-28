// Foundation seam: iOS 16's LocalizedStringResource on top of iOS 15.6 String(localized:).
import Foundation

public struct LocalizedStringResource: Sendable {
    public enum BundleDescription: Sendable {
        case main
        case forClass(AnyClass)
        case atURL(URL)
    }

    public var key: String
    public var defaultValue: String.LocalizationValue
    public var table: String?
    public var locale: Locale
    public var bundle: BundleDescription

    public init(stringLiteral value: String) {
        key = value
        defaultValue = String.LocalizationValue(value)
        table = nil
        locale = .current
        bundle = .main
    }

    public init(stringInterpolation: String.LocalizationValue.StringInterpolation) {
        self.init(stringLiteral: String(localized: String.LocalizationValue(stringInterpolation: stringInterpolation)))
    }

    public init(key: String) {
        self.init(stringLiteral: key)
    }

    public init(_ keyAndValue: String.LocalizationValue, table: String? = nil, locale: Locale = .current,
                bundle: BundleDescription = .main, comment: StaticString? = nil) {
        key = String(describing: keyAndValue)
        defaultValue = keyAndValue
        self.table = table
        self.locale = locale
        self.bundle = bundle
    }

    public init(_ key: StaticString, defaultValue: String.LocalizationValue, table: String? = nil,
                locale: Locale = .current, bundle: BundleDescription = .main, comment: StaticString? = nil) {
        self.key = key.description
        self.defaultValue = defaultValue
        self.table = table
        self.locale = locale
        self.bundle = bundle
    }
}

extension String {
    public init(localized resource: LocalizedStringResource) {
        self = NSLocalizedString(resource.key, comment: "")
    }
}
