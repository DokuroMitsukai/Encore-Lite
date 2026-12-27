// Foundation seam: iOS 16's AttributedString.AttributeRunBoundaries.
import Foundation

extension AttributedString {
    public enum AttributeRunBoundaries: Hashable, Sendable {
        case paragraph
        case character(Character)
    }
}
