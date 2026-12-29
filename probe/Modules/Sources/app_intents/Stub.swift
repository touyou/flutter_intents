import AppIntents
import Foundation

public class AppIntentsPlugin {
    public static var onscreenEntityResolver: ((String, String) -> EntityIdentifier?)?
    public static func getCached(forKey key: String) -> Any? { nil }
    public static func setPendingAction(identifier: String, params: [String: Any]) {}
    public static func registerShortcutParameterUpdater(
        entityCacheKeys: [String],
        _ updater: @escaping () -> Void
    ) {}
}
