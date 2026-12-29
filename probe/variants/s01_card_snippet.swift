import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 17.0, *)
struct Plain17: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Plain17"
    static var defaultQuery = Plain17Query()
    var id: String
    var name: String

    init(id: String, name: String) { self.id = id; self.name = name }
    var displayRepresentation: DisplayRepresentation { "Plain17" }
}
@available(iOS 17.0, *)
struct Plain17Query: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [Plain17] { [] }
    func suggestedEntities() async throws -> [Plain17] { [] }
}

@available(iOS 27.3, *)
extension Plain17: SnippetRepresentableEntity {
    static var snippet: some EntitySnippetContent<Plain17> {
        CardSnippet(supportedFamilies: [.standard, .compact]) { entity, _ in
            Text("\(entity.name)")
        }
    }
}
