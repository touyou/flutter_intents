import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppIntent(schema: .journal.createAudioEntry)
struct J: AppIntent {
    static var title: LocalizedStringResource = "J"
    static var description = IntentDescription("Does J")

    func perform() async throws -> some IntentResult { return .result() }
}

