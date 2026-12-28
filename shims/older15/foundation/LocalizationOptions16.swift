// Foundation seam: iOS 16's AttributedString.LocalizationOptions.
// Compiled separately from the main seam so the SDK's nested type name stays usable there.
import Foundation

extension AttributedString {
    public struct LocalizationOptions: Sendable {
        public var replacements: [any CVarArg]?
        public var applyReplacementIndexAttribute: Bool

        public init() {
            replacements = nil
            applyReplacementIndexAttribute = false
        }
    }
}
