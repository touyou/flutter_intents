import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppIntent(schema: .audio.createStation)
struct MkStation: AppIntent {
    static var title: LocalizedStringResource = "MkStation"
    static var description = IntentDescription("Does MkStation")

    func perform() async throws -> some IntentResult { return .result() }
}
@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension MkStation: ToolIntent {}
