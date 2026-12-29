import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppEntity(schema: .books.book)
struct BookE: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "BookE"
    static var defaultQuery = BookEQuery()
    var id: String
    var title: String
    var seriesTitle: String?
    var author: String?
    var genre: String?
    var purchaseDate: Date?
    var url: URL?

    init(id: String, title: String, seriesTitle: String?, author: String?, genre: String?, purchaseDate: Date?, url: URL?) { self.id = id; self.title = title; self.seriesTitle = seriesTitle; self.author = author; self.genre = genre; self.purchaseDate = purchaseDate; self.url = url }
    var displayRepresentation: DisplayRepresentation { "BookE" }
}
@available(iOS 27.0, *)
struct BookEQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [BookE] { [] }
    func suggestedEntities() async throws -> [BookE] { [] }
}
