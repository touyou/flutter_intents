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

@MainActor
enum Onscreen {
    static func bind(_ activity: NSUserActivity, id: String) {
        if #available(iOS 18.2, *) {
            activity.appEntityIdentifier = EntityIdentifier(for: Plain17.self, identifier: id)
        }
    }
    static func elements(_ view: UIView) {
        if #available(iOS 18.4, *) {
            view.appEntityUIElementProvider = { view, context in
                [AppEntityUIElement(identifier: EntityIdentifier(for: Plain17.self, identifier: "x"), bounds: .zero, state: .init(isSelected: true))]
            }
        }
        if #available(iOS 18.2, *) {
            view.appEntityIdentifier = EntityIdentifier(for: Plain17.self, identifier: "x")
        }
    }
}
