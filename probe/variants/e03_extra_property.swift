import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppEntity(schema: .photos.recognizedPerson)
struct PersonE: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "PersonE"
    static var defaultQuery = PersonEQuery()
    var id: String
    var name: String
    var isFavorite: Bool
    var nickname: String

    init(id: String, name: String, isFavorite: Bool, nickname: String) { self.id = id; self.name = name; self.isFavorite = isFavorite; self.nickname = nickname }
    var displayRepresentation: DisplayRepresentation { "PersonE" }
}
@available(iOS 27.0, *)
struct PersonEQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [PersonE] { [] }
    func suggestedEntities() async throws -> [PersonE] { [] }
}
