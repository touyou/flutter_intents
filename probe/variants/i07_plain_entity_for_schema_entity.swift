import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
struct PlainE: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "PlainE"
    static var defaultQuery = PlainEQuery()
    var id: String
    var name: String

    init(id: String, name: String) { self.id = id; self.name = name }
    var displayRepresentation: DisplayRepresentation { "PlainE" }
}
@available(iOS 27.0, *)
struct PlainEQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [PlainE] { [] }
    func suggestedEntities() async throws -> [PlainE] { [] }
}

@available(iOS 27.0, *)
@AppIntent(schema: .whiteboard.openBoard)
struct OpenB: AppIntent {
    static var title: LocalizedStringResource = "OpenB"
    static var description = IntentDescription("Does OpenB")
    @Parameter(title: "target")
    var target: PlainE
    func perform() async throws -> some IntentResult { return .result() }
}

