import SwiftUI

// iOS 16 added the optional weight/design overload of Font.system(size:weight:design:).
// The legacy SwiftUI overload on iOS 15.6 takes both arguments non-optionally.
@_silgen_name("$s7SwiftUI4FontV6system4size6weight6designAC12CoreGraphics7CGFloatV_AC6WeightVAC6DesignOtFZ")
private func encoreLegacyFontSystem(_ size: CGFloat, _ weight: Font.Weight, _ design: Font.Design) -> Font

extension Font {
    @_silgen_name("$s7SwiftUI4FontV6system4size6weight6designAC12CoreGraphics7CGFloatV_AC6WeightVSgAC6DesignOSgtFZ")
    public static func encoreSystem(size: CGFloat, weight: Font.Weight? = nil, design: Font.Design? = nil) -> Font {
        encoreLegacyFontSystem(size, weight ?? .regular, design ?? .default)
    }
}
