// Foundation seam: iOS 16's LocalizedStringResource on top of iOS 15.6 String(localized:).
import Foundation

public struct LocalizedStringResource: Hashable, Codable, Sendable {
    public var key: String

    public init(stringLiteral value: String) {
        key = value
    }

    public init(stringInterpolation: String.LocalizationValue.StringInterpolation) {
        key = String(localized: String.LocalizationValue(stringInterpolation: stringInterpolation))
    }

    public init(key: String) {
        self.key = key
    }
}

extension String {
    public init(localized resource: LocalizedStringResource) {
        self = NSLocalizedString(resource.key, comment: "")
    }
}
