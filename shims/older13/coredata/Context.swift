// Core Data's throwing performAndWait on iOS 13.
import CoreData

private func encorePerformAndWait<T>(_ context: NSManagedObjectContext, _ block: () throws -> T) rethrows -> T {
    try withoutActuallyEscaping(block) { block -> T in
        var result: Result<T, Error>?
        let legacy: (@escaping () -> Void) -> Void = context.performAndWait
        legacy {
            result = Result { try block() }
        }
        return try result!.get()
    }
}

extension NSManagedObjectContext {
    public func performAndWait<T>(_ block: () throws -> T) rethrows -> T {
        try encorePerformAndWait(self, block)
    }
}
