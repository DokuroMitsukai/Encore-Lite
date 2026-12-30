// os.Logger (iOS 14) on iOS 13.
// Module EncoreOS13, module-abi-name os.
import os.log

public struct Logger {
    private let object: OSLog

    @_silgen_name("$s2os6LoggerV9subsystem8categoryACSS_SStcfC")
    public init(subsystem: String, category: String) {
        self.object = OSLog(subsystem: subsystem, category: category)
    }

    public var logObject: OSLog {
        @_silgen_name("$s2os6LoggerV9logObjectSo03OS_a1_C0Cvg")
        get { object }
    }
}
