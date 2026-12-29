import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppIntent(schema: .system.searchInApp)
struct S: AppIntent {
    static var title: LocalizedStringResource = "S"
    static var searchScopes: [StringSearchScope] = [.general]
    @Parameter(title: "criteria") var criteria: StringSearchCriteria
    func perform() async throws -> some IntentResult { .result() }
}