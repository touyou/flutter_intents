import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 17.0, *)

struct Plain: AppIntent {
    static var title: LocalizedStringResource = "Plain"
    static var description = IntentDescription("Does Plain")
    @Parameter(title: "text")
    var text: String
    func perform() async throws -> some IntentResult { return .result() }
}
@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension Plain: ToolIntent {}
