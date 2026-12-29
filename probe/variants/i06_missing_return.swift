import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppIntent(schema: .journal.createEntry)
struct CreateAlarm: AppIntent {
    static var title: LocalizedStringResource = "CreateAlarm"
    static var description = IntentDescription("Does CreateAlarm")

    func perform() async throws -> some IntentResult { return .result() }
}

