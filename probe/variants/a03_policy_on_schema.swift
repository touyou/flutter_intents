import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.3, *)
@AppEntity(schema: .photos.recognizedPerson)
struct PersonE: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "PersonE"
    static var defaultQuery = PersonEQuery()
    var id: String
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }
    var name: String
    var isFavorite: Bool
    init(id: String, name: String, isFavorite: Bool) { self.id = id; self.name = name; self.isFavorite = isFavorite }
    var displayRepresentation: DisplayRepresentation { "PersonE" }
}
@available(iOS 27.3, *)
struct PersonEQuery: EntityQuery { func entities(for identifiers: [String]) async throws -> [PersonE] { [] } }
