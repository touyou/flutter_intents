import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppEntity(schema: .photos.asset)
struct AssetE: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "AssetE"
    static var defaultQuery = AssetEQuery()
    var id: String
    var isFavorite: Bool
    var isHidden: Bool
    var hasSuggestedEdits: Bool

    init(id: String, isFavorite: Bool, isHidden: Bool, hasSuggestedEdits: Bool) { self.id = id; self.isFavorite = isFavorite; self.isHidden = isHidden; self.hasSuggestedEdits = hasSuggestedEdits }
    var displayRepresentation: DisplayRepresentation { "AssetE" }
}
@available(iOS 27.0, *)
struct AssetEQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [AssetE] { [] }
    func suggestedEntities() async throws -> [AssetE] { [] }
}
