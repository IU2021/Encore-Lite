// Swift.Duration (iOS 16) on iOS 15.6. Field order and Codable format follow
// swift-6.4.2 stdlib/public/core/Duration.swift; arithmetic uses the backported Int128.
@frozen
public struct Duration: Sendable {
    public var _low: UInt64
    public var _high: Int64

    @inlinable
    public init(_high: Int64, low: UInt64) {
        self._high = _high
        self._low = low
    }

    public init(secondsComponent: Int64, attosecondsComponent: Int64) {
        let scale: Int128 = 1_000_000_000_000_000_000
        self.init(_encoreBits: Int128(secondsComponent) * scale + Int128(attosecondsComponent))
    }

    public var components: (seconds: Int64, attoseconds: Int64) {
        let scale: Int128 = 1_000_000_000_000_000_000
        let value = _encoreAttoseconds
        return (Int64(value / scale), Int64(value % scale))
    }

    public static func seconds<T: BinaryInteger>(_ seconds: T) -> Duration {
        guard let high = Int64(exactly: seconds >> 64) else { fatalError("Duration overflow") }
        let low = UInt64(truncatingIfNeeded: seconds)
        let lowScaled = low.multipliedFullWidth(by: 1_000_000_000_000_000_000)
        let highScaled = high * 1_000_000_000_000_000_000
        return Duration(_high: highScaled + Int64(lowScaled.high), low: lowScaled.low)
    }

    private init(_ seconds: Double, scale: UInt64) {
        let integralPart = seconds.rounded(.towardZero)
        let fractionalPart = seconds - integralPart
        let value = Int128(integralPart) * Int128(scale)
            + Int128((fractionalPart * Double(scale)).rounded())
        self.init(_encoreBits: value)
    }

    public static func seconds(_ seconds: Double) -> Duration {
        Duration(seconds, scale: 1_000_000_000_000_000_000)
    }

    public static func milliseconds<T: BinaryInteger>(_ milliseconds: T) -> Duration {
        guard let high = Int64(exactly: milliseconds >> 64) else { fatalError("Duration overflow") }
        let low = UInt64(truncatingIfNeeded: milliseconds)
        let lowScaled = low.multipliedFullWidth(by: 1_000_000_000_000_000)
        let highScaled = high * 1_000_000_000_000_000
        return Duration(_high: highScaled + Int64(lowScaled.high), low: lowScaled.low)
    }

    public static func milliseconds(_ milliseconds: Double) -> Duration {
        Duration(milliseconds, scale: 1_000_000_000_000_000)
    }

    public static func microseconds<T: BinaryInteger>(_ microseconds: T) -> Duration {
        guard let high = Int64(exactly: microseconds >> 64) else { fatalError("Duration overflow") }
        let low = UInt64(truncatingIfNeeded: microseconds)
        let lowScaled = low.multipliedFullWidth(by: 1_000_000_000_000)
        let highScaled = high * 1_000_000_000_000
        return Duration(_high: highScaled + Int64(lowScaled.high), low: lowScaled.low)
    }

    public static func microseconds(_ microseconds: Double) -> Duration {
        Duration(microseconds, scale: 1_000_000_000_000)
    }

    public static func nanoseconds<T: BinaryInteger>(_ nanoseconds: T) -> Duration {
        guard let high = Int64(exactly: nanoseconds >> 64) else { fatalError("Duration overflow") }
        let low = UInt64(truncatingIfNeeded: nanoseconds)
        let lowScaled = low.multipliedFullWidth(by: 1_000_000_000)
        let highScaled = high * 1_000_000_000
        return Duration(_high: highScaled + Int64(lowScaled.high), low: lowScaled.low)
    }

    public static func nanoseconds(_ nanoseconds: Double) -> Duration {
        Duration(nanoseconds, scale: 1_000_000_000)
    }

    private var _encoreAttoseconds: Int128 {
        Int128(_low: _low, _high: _high)
    }

    private init(_encoreBits value: Int128) {
        self.init(_high: value._high, low: value._low)
    }
}

extension Duration: Codable {
    public init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        let high = try container.decode(Int64.self)
        let low = try container.decode(UInt64.self)
        self.init(_high: high, low: low)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(_high)
        try container.encode(_low)
    }
}

extension Duration: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(_encoreAttoseconds)
    }
}

extension Duration: Comparable {
    public static func == (lhs: Duration, rhs: Duration) -> Bool {
        lhs._encoreAttoseconds == rhs._encoreAttoseconds
    }

    public static func < (lhs: Duration, rhs: Duration) -> Bool {
        lhs._encoreAttoseconds < rhs._encoreAttoseconds
    }
}

extension Duration: AdditiveArithmetic {
    public static var zero: Duration { Duration(_encoreBits: 0) }

    public static func + (lhs: Duration, rhs: Duration) -> Duration {
        Duration(_encoreBits: lhs._encoreAttoseconds + rhs._encoreAttoseconds)
    }

    public static func - (lhs: Duration, rhs: Duration) -> Duration {
        Duration(_encoreBits: lhs._encoreAttoseconds - rhs._encoreAttoseconds)
    }

    public static func += (lhs: inout Duration, rhs: Duration) {
        lhs = lhs + rhs
    }

    public static func -= (lhs: inout Duration, rhs: Duration) {
        lhs = lhs - rhs
    }
}

extension Duration {
    public static func / (lhs: Duration, rhs: Double) -> Duration {
        Duration(_encoreBits: Int128(Double(lhs._encoreAttoseconds) / rhs))
    }

    public static func /= (lhs: inout Duration, rhs: Double) {
        lhs = lhs / rhs
    }

    public static func / <T: BinaryInteger>(lhs: Duration, rhs: T) -> Duration {
        Duration(_encoreBits: lhs._encoreAttoseconds / Int128(rhs))
    }

    public static func /= <T: BinaryInteger>(lhs: inout Duration, rhs: T) {
        lhs = lhs / rhs
    }

    public static func / (lhs: Duration, rhs: Duration) -> Double {
        Double(lhs._encoreAttoseconds) / Double(rhs._encoreAttoseconds)
    }

    public static func * (lhs: Duration, rhs: Double) -> Duration {
        Duration(_encoreBits: Int128(Double(lhs._encoreAttoseconds) * rhs))
    }

    public static func * <T: BinaryInteger>(lhs: Duration, rhs: T) -> Duration {
        Duration(_encoreBits: lhs._encoreAttoseconds * Int128(rhs))
    }

    public static func *= <T: BinaryInteger>(lhs: inout Duration, rhs: T) {
        lhs = lhs * rhs
    }
}

extension Duration: CustomStringConvertible {
    public var description: String {
        (Double(_encoreAttoseconds) / 1e18).description + " seconds"
    }
}
