// Foundation seam: iOS 16's AttributedString.AttributeRunBoundaries.
import Foundation

extension AttributedString {
    public enum AttributeRunBoundaries: Hashable, Sendable {
        case paragraph
        case character(Character)
    }
}

extension AttributedStringKey {
    public static var runBoundaries: AttributedString.EncoreFoundationSeam::AttributeRunBoundaries? { nil }
    public static var inheritedByAddedText: Bool { true }
    public static var invalidationConditions: Set<AttributedString.AttributeInvalidationCondition>? { nil }
}

extension AttributedString.LocalizationOptions {
    // iOS 16's LocalizationOptions is a frozen value with default-zero fields
    // (replacements nil, applyReplacementIndexAttribute false).
    public init() {
        let size = MemoryLayout<Self>.size
        let alignment = MemoryLayout<Self>.alignment
        self = withUnsafeTemporaryAllocation(byteCount: max(size, 1), alignment: max(alignment, 1)) { buffer in
            for index in buffer.indices { buffer[index] = 0 }
            return UnsafeRawPointer(buffer.baseAddress!).load(as: Self.self)
        }
    }
}
