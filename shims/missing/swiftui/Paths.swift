// Path's boolean operations (iOS 17). CoreGraphics has had them since iOS 16. Unlike most missing functions these cannot
// be answered with zero: that is not a valid Path, and SwiftUI traps on the first use of it.
import CoreGraphics
import SwiftUI

extension Path {
    private func combined(_ other: Path, _ eoFill: Bool, _ operation: (CGPath) -> (CGPath, CGPathFillRule) -> CGPath) -> Path {
        Path(operation(cgPath)(other.cgPath, eoFill ? .evenOdd : .winding))
    }

    private func appended(_ other: Path) -> Path {
        var path = self
        path.addPath(other)
        return path
    }

    @_silgen_name("$s7SwiftUI4PathV5union_6eoFillA2C_SbtF")
    public func encoreUnion(_ other: Path, eoFill: Bool) -> Path {
#if ENCORE_IOS15
        appended(other)
#else
        combined(other, eoFill, CGPath.union(_:using:))
#endif
    }

    @_silgen_name("$s7SwiftUI4PathV12intersection_6eoFillA2C_SbtF")
    public func encoreIntersection(_ other: Path, eoFill: Bool) -> Path {
#if ENCORE_IOS15
        Path()
#else
        combined(other, eoFill, CGPath.intersection(_:using:))
#endif
    }

    @_silgen_name("$s7SwiftUI4PathV11subtracting_6eoFillA2C_SbtF")
    public func encoreSubtracting(_ other: Path, eoFill: Bool) -> Path {
#if ENCORE_IOS15
        self
#else
        combined(other, eoFill, CGPath.subtracting(_:using:))
#endif
    }

    @_silgen_name("$s7SwiftUI4PathV19symmetricDifference_6eoFillA2C_SbtF")
    public func encoreSymmetricDifference(_ other: Path, eoFill: Bool) -> Path {
#if ENCORE_IOS15
        appended(other)
#else
        combined(other, eoFill, CGPath.symmetricDifference(_:using:))
#endif
    }

    @_silgen_name("$s7SwiftUI4PathV16lineIntersection_6eoFillA2C_SbtF")
    public func encoreLineIntersection(_ other: Path, eoFill: Bool) -> Path {
#if ENCORE_IOS15
        Path()
#else
        combined(other, eoFill, CGPath.lineIntersection(_:using:))
#endif
    }

    @_silgen_name("$s7SwiftUI4PathV15lineSubtraction_6eoFillA2C_SbtF")
    public func encoreLineSubtraction(_ other: Path, eoFill: Bool) -> Path {
#if ENCORE_IOS15
        self
#else
        combined(other, eoFill, CGPath.lineSubtracting(_:using:))
#endif
    }

    @_silgen_name("$s7SwiftUI4PathV10normalized6eoFillACSb_tF")
    public func encoreNormalized(eoFill: Bool) -> Path {
#if ENCORE_IOS15
        self
#else
        Path(cgPath.normalized(using: eoFill ? .evenOdd : .winding))
#endif
    }
}
