// Swift.Double.init(Substring) (Swift 5.3) on iOS 13's libswiftCore.
// Module EncoreSwift13, module-abi-name Swift.
extension Double {
    @_silgen_name("$sSdySdSgSscfC")
    public init?(encoreSubstring substring: Substring) {
        guard let value = Double(String(substring)) else { return nil }
        self = value
    }
}
