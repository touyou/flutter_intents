import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppEntity(schema: .whiteboard.board)
struct BoardE: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "BoardE"
    static var defaultQuery = BoardEQuery()
    var id: String
    var title: String
    var creationDate: Date
    var lastModificationDate: Date

    init(id: String, title: String, creationDate: Date, lastModificationDate: Date) { self.id = id; self.title = title; self.creationDate = creationDate; self.lastModificationDate = lastModificationDate }
    var displayRepresentation: DisplayRepresentation { "BoardE" }
}
@available(iOS 27.0, *)
struct BoardEQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [BoardE] { [] }
    func suggestedEntities() async throws -> [BoardE] { [] }
}
@available(iOS 27.0, *)
extension BoardEQuery: EntityStringQuery { func entities(matching string: String) async throws -> [BoardE] { [] } }
@available(iOS 27.0, *)
@AppIntent(schema: .whiteboard.createBoard)
struct CreateB: AppIntent {
    static var title: LocalizedStringResource = "CreateB"
    static var description = IntentDescription("Does CreateB")
    @Parameter(title: "title")
    var title: String?
    func perform() async throws -> some IntentResult & ReturnsValue<BoardE> { return .result(value: BoardE(id: "", title: "", creationDate: .now, lastModificationDate: .now)) }
}

