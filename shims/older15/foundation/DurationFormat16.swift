// Foundation seam: iOS 16's Duration.TimeFormatStyle and Duration.UnitsFormatStyle.
// Stored properties match the shape reflected by DurationStyles.swift; formatting uses
// DateComponentsFormatter / MeasurementFormatter available on iOS 15.6.
import Foundation

extension Duration {
    public struct TimeFormatStyle: FormatStyle, Sendable {
        public struct Pattern: Hashable, Codable, Sendable {
            enum Fields: Hashable, Codable, Sendable {
                case hourMinute(roundSeconds: FloatingPointRoundingRule)
                case hourMinuteSecond(fractionalSecondsLength: Int, roundFractionalSeconds: FloatingPointRoundingRule)
                case minuteSecond(fractionalSecondsLength: Int, roundFractionalSeconds: FloatingPointRoundingRule)
            }
            var fields: Fields
            var paddingForLargestField: Int?

            init(fields: Fields, paddingForLargestField: Int? = nil) {
                self.fields = fields
                self.paddingForLargestField = paddingForLargestField
            }

            public static var hourMinute: Pattern {
                .init(fields: .hourMinute(roundSeconds: .toNearestOrEven))
            }
            public static func hourMinute(padHourToLength: Int, roundSeconds: FloatingPointRoundingRule = .toNearestOrEven) -> Pattern {
                .init(fields: .hourMinute(roundSeconds: roundSeconds), paddingForLargestField: padHourToLength)
            }
            public static var hourMinuteSecond: Pattern {
                .init(fields: .hourMinuteSecond(fractionalSecondsLength: 0, roundFractionalSeconds: .toNearestOrEven))
            }
            public static func hourMinuteSecond(padHourToLength: Int, fractionalSecondsLength: Int = 0,
                                                roundFractionalSeconds: FloatingPointRoundingRule = .toNearestOrEven) -> Pattern {
                .init(fields: .hourMinuteSecond(fractionalSecondsLength: fractionalSecondsLength,
                                                roundFractionalSeconds: roundFractionalSeconds),
                      paddingForLargestField: padHourToLength)
            }
            public static var minuteSecond: Pattern {
                .init(fields: .minuteSecond(fractionalSecondsLength: 0, roundFractionalSeconds: .toNearestOrEven))
            }
            public static func minuteSecond(padMinuteToLength: Int, fractionalSecondsLength: Int = 0,
                                            roundFractionalSeconds: FloatingPointRoundingRule = .toNearestOrEven) -> Pattern {
                .init(fields: .minuteSecond(fractionalSecondsLength: fractionalSecondsLength,
                                            roundFractionalSeconds: roundFractionalSeconds),
                      paddingForLargestField: padMinuteToLength)
            }
        }

        public struct Attributed: FormatStyle, Sendable {
            var pattern: Pattern
            var locale: Locale

            init(pattern: Pattern, locale: Locale) {
                self.pattern = pattern
                self.locale = locale
            }

            public func format(_ value: Duration) -> AttributedString {
                AttributedString(Duration.EncoreFoundationSeam::TimeFormatStyle(pattern: pattern, locale: locale).format(value))
            }

            public func locale(_ locale: Locale) -> Self {
                var copy = self
                copy.locale = locale
                return copy
            }
        }

        var _attributed: Attributed

        public var pattern: Pattern {
            get { _attributed.pattern }
            set { _attributed.pattern = newValue }
        }
        public var locale: Locale {
            get { _attributed.locale }
            set { _attributed.locale = newValue }
        }
        public var attributed: Attributed { _attributed }

        public init(pattern: Pattern, locale: Locale = .autoupdatingCurrent) {
            _attributed = Attributed(pattern: pattern, locale: locale)
        }

        public func format(_ value: Duration) -> String {
            let components = value.components
            let decimalSeparator = locale.decimalSeparator ?? "."
            var total = Double(components.seconds) + Double(components.attoseconds) / 1e18
            let isNegative = total < 0
            total = abs(total)

            let fractionalDigits: Int
            let rounding: FloatingPointRoundingRule
            let includeHours: Bool
            let pad: Int
            switch pattern.fields {
            case .hourMinute(let rule):
                fractionalDigits = 0; rounding = rule; includeHours = true; pad = pattern.paddingForLargestField ?? 1
            case .hourMinuteSecond(let digits, let rule):
                fractionalDigits = max(0, digits); rounding = rule; includeHours = true
                pad = pattern.paddingForLargestField ?? 1
            case .minuteSecond(let digits, let rule):
                fractionalDigits = max(0, digits); rounding = rule; includeHours = false
                pad = pattern.paddingForLargestField ?? 1
            }

            let scale = pow(10.0, Double(fractionalDigits))
            let rounded = (total * scale).rounded(rounding) / scale
            let whole = Int(rounded)
            let fraction = rounded - Double(whole)
            let seconds = whole % 60
            let minutesTotal = whole / 60
            let minutes = minutesTotal % 60
            let hours = minutesTotal / 60

            func padded(_ number: Int, _ width: Int) -> String {
                String(format: "%0\(max(width, String(number).count))d", number)
            }

            var text: String
            if includeHours {
                let hourText = padded(hours, pad)
                text = fractionalDigits > 0 ? "\(hourText):\(padded(minutes, 2)):\(padded(seconds, 2))"
                                            : "\(hourText):\(padded(minutes, 2)):\(padded(seconds, 2))"
            } else {
                let minuteText = padded(minutesTotal, pad)
                text = fractionalDigits > 0 ? "\(minuteText):\(padded(seconds, 2))"
                                            : "\(minuteText):\(padded(seconds, 2))"
            }
            if fractionalDigits > 0 {
                let digits = String(format: "%.\(fractionalDigits)f", fraction).dropFirst(2)
                text += decimalSeparator + digits
            }
            return isNegative ? "-" + text : text
        }

        public func locale(_ locale: Locale) -> Self {
            var copy = self
            copy.locale = locale
            return copy
        }
    }

    public struct UnitsFormatStyle: FormatStyle, Sendable {
        public struct UnitWidth: Codable, Hashable, Sendable {
            enum Kind: Int, Codable, Hashable, Sendable { case wide, abbreviated, condensedAbbreviated, narrow }
            var kind: Kind
            private init(_ kind: Kind) { self.kind = kind }
            public static var wide: UnitWidth { .init(.wide) }
            public static var abbreviated: UnitWidth { .init(.abbreviated) }
            public static var condensedAbbreviated: UnitWidth { .init(.condensedAbbreviated) }
            public static var narrow: UnitWidth { .init(.narrow) }
        }

        public struct Unit: Codable, Hashable, Sendable {
            enum Kind: Int, Codable, Hashable, CaseIterable, Sendable {
                case weeks, days, hours, minutes, seconds, milliseconds, microseconds, nanoseconds
            }
            var kind: Kind
            private init(_ kind: Kind) { self.kind = kind }
            public static var weeks: Unit { .init(.weeks) }
            public static var days: Unit { .init(.days) }
            public static var hours: Unit { .init(.hours) }
            public static var minutes: Unit { .init(.minutes) }
            public static var seconds: Unit { .init(.seconds) }
            public static var milliseconds: Unit { .init(.milliseconds) }
            public static var microseconds: Unit { .init(.microseconds) }
            public static var nanoseconds: Unit { .init(.nanoseconds) }

            var secondsCoefficient: Double {
                switch kind {
                case .weeks: return 604_800
                case .days: return 86_400
                case .hours: return 3_600
                case .minutes: return 60
                case .seconds: return 1
                case .milliseconds: return 0.001
                case .microseconds: return 0.000_001
                case .nanoseconds: return 0.000_000_001
                }
            }
        }

        public struct ZeroValueUnitsDisplayStrategy: Codable, Hashable, Sendable {
            var length: Int
            private init(length: Int) { self.length = length }
            public static var hide: ZeroValueUnitsDisplayStrategy { .init(length: 0) }
            public static func show(length: Int) -> ZeroValueUnitsDisplayStrategy { .init(length: length) }
        }

        public struct FractionalPartDisplayStrategy: Codable, Hashable, Sendable {
            public var minimumLength: Int
            public var maximumLength: Int
            public var roundingRule: FloatingPointRoundingRule
            public var roundingIncrement: Double?

            public init(minimumLength: Int = 0, maximumLength: Int = 0,
                        roundingRule: FloatingPointRoundingRule = .toNearestOrEven,
                        roundingIncrement: Double? = nil) {
                self.minimumLength = minimumLength
                self.maximumLength = maximumLength
                self.roundingRule = roundingRule
                self.roundingIncrement = roundingIncrement
            }

            public static var hide: FractionalPartDisplayStrategy { .init() }
        }

        public struct Attributed: FormatStyle, Sendable {
            var style: Duration.EncoreFoundationSeam::UnitsFormatStyle
            init(style: Duration.EncoreFoundationSeam::UnitsFormatStyle) { self.style = style }
            public func format(_ value: Duration) -> AttributedString {
                AttributedString(style.format(value))
            }
            public func locale(_ locale: Locale) -> Self {
                Self(style: style.locale(locale))
            }
        }

        public var allowedUnits: Set<Unit>
        public var width: UnitWidth
        public var maximumUnitCount: Int?
        public var zeroValueUnitsDisplay: ZeroValueUnitsDisplayStrategy
        public var valueLength: Int?
        public var fractionalPartDisplay: FractionalPartDisplayStrategy
        public var locale: Locale = .autoupdatingCurrent

        public init(allowedUnits: Set<Unit>, width: UnitWidth = .abbreviated,
                    maximumUnitCount: Int? = nil, zeroValueUnits: ZeroValueUnitsDisplayStrategy = .hide,
                    valueLength: Int? = nil, fractionalPart: FractionalPartDisplayStrategy = .hide) {
            self.allowedUnits = allowedUnits
            self.width = width
            self.maximumUnitCount = maximumUnitCount
            self.zeroValueUnitsDisplay = zeroValueUnits
            self.valueLength = valueLength
            self.fractionalPartDisplay = fractionalPart
        }

        public var attributed: Attributed { Attributed(style: self) }

        public func format(_ value: Duration) -> String {
            let components = value.components
            let total = Double(components.seconds) + Double(components.attoseconds) / 1e18
            let ordered = [Unit.weeks, .days, .hours, .minutes, .seconds, .milliseconds, .microseconds, .nanoseconds]
                .filter { allowedUnits.contains($0) }
            guard let smallest = ordered.last else { return "" }

            let hasSubsecond = smallest.kind == .milliseconds || smallest.kind == .microseconds || smallest.kind == .nanoseconds
            if !hasSubsecond && smallest.kind == .seconds && fractionalPartDisplay.maximumLength == 0 {
                let formatter = DateComponentsFormatter()
                var units: NSCalendar.Unit = []
                for unit in ordered {
                    switch unit.kind {
                    case .weeks: units.insert(.weekOfYear)
                    case .days: units.insert(.day)
                    case .hours: units.insert(.hour)
                    case .minutes: units.insert(.minute)
                    case .seconds: units.insert(.second)
                    default: break
                    }
                }
                formatter.allowedUnits = units
                switch width.kind {
                case .wide: formatter.unitsStyle = .full
                case .abbreviated: formatter.unitsStyle = .abbreviated
                case .condensedAbbreviated: formatter.unitsStyle = .short
                case .narrow: formatter.unitsStyle = .abbreviated
                }
                if let maximumUnitCount { formatter.maximumUnitCount = maximumUnitCount }
                formatter.zeroFormattingBehavior = zeroValueUnitsDisplay.length > 0 ? .pad : .dropTrailing
                if let result = formatter.string(from: total), !result.isEmpty { return result }
            }

            let absolute = abs(total)
            let sign = total < 0 ? "-" : ""
            var remaining = absolute
            var parts: [String] = []
            let numberFormatter = NumberFormatter()
            numberFormatter.locale = locale
            numberFormatter.minimumFractionDigits = fractionalPartDisplay.minimumLength
            numberFormatter.maximumFractionDigits = max(fractionalPartDisplay.maximumLength,
                                                        smallest.kind == .milliseconds ? 3 : smallest.kind == .microseconds ? 6 : smallest.kind == .nanoseconds ? 9 : 0)
            for unit in ordered {
                if let maximum = maximumUnitCount, parts.count >= maximum { break }
                let quantity = remaining / unit.secondsCoefficient
                let roundedQuantity: Double
                if unit != smallest {
                    roundedQuantity = quantity.rounded(.towardZero)
                } else {
                    roundedQuantity = quantity
                }
                remaining -= roundedQuantity * unit.secondsCoefficient
                if roundedQuantity == 0 && zeroValueUnitsDisplay.length == 0 { continue }
                let valueText = numberFormatter.string(from: NSNumber(value: roundedQuantity)) ?? String(roundedQuantity)
                let label = localizedUnit(unit, value: roundedQuantity)
                parts.append("\(valueText) \(label)")
            }
            return parts.isEmpty ? sign + "0" : sign + parts.joined(separator: " ")
        }

        private func localizedUnit(_ unit: Unit, value: Double) -> String {
            let style: MeasurementFormatter.UnitStyle
            switch width.kind {
            case .wide: style = .long
            case .abbreviated: style = .medium
            case .condensedAbbreviated: style = .short
            case .narrow: style = .short
            }
            let measurement: Measurement<UnitDuration>?
            switch unit.kind {
            case .hours: measurement = Measurement(value: 1, unit: UnitDuration.hours)
            case .minutes: measurement = Measurement(value: 1, unit: UnitDuration.minutes)
            case .seconds: measurement = Measurement(value: 1, unit: UnitDuration.seconds)
            case .milliseconds: measurement = Measurement(value: 1, unit: UnitDuration.milliseconds)
            case .microseconds: measurement = Measurement(value: 1, unit: UnitDuration.microseconds)
            case .nanoseconds: measurement = Measurement(value: 1, unit: UnitDuration.nanoseconds)
            case .weeks, .days: measurement = nil
            }
            if let measurement {
                let formatter = MeasurementFormatter()
                formatter.unitOptions = .providedUnit
                formatter.unitStyle = style
                let full = formatter.string(from: measurement)
                return full.replacingOccurrences(of: formatter.numberFormatter.string(from: 1) ?? "1", with: "").trimmingCharacters(in: .whitespaces)
            }
            let formatter = DateComponentsFormatter()
            formatter.allowedUnits = unit.kind == .weeks ? [.weekOfYear] : [.day]
            formatter.unitsStyle = style == .long ? .full : style == .medium ? .abbreviated : .short
            let text = formatter.string(from: unit.secondsCoefficient) ?? ""
            let number = NumberFormatter().string(from: 1) ?? "1"
            return text.replacingOccurrences(of: number, with: "").trimmingCharacters(in: .whitespaces)
        }

        public func locale(_ locale: Locale) -> Self {
            var copy = self
            copy.locale = locale
            return copy
        }
    }
}
