// Foundation seam: iOS 16's AttributedString.AttributeRunBoundaries.
// Compiled in its own module so the main seam can keep using the SDK's type name.
import Foundation

extension AttributedString {
    public enum AttributeRunBoundaries: Hashable, Sendable {
        case paragraph
        case character(Character)
    }
}
