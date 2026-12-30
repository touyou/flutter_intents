// GENERATED FOR VERIFICATION ONLY
import AppIntents
import AppIntentsBridge
import SwiftUI
import app_intents
import CoreSpotlight

@available(iOS 17.0, *)
enum TabEnum: String, AppEnum {
    case home
    case team
    case other

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Tab"

    static var caseDisplayRepresentations: [TabEnum: DisplayRepresentation] = [
        .home: .init(title: "Home", image: .init(systemName: "house")),
        .team: .init(title: "Team", image: .init(named: "team", isTemplate: true)),
        .other: "Other"
    ]
}

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2) && !os(watchOS) && !os(tvOS)
@available(iOS 27.3, *)
@AppEntity(.generable)
struct PlaceSearch: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Place Search"

    @Property(title: "Text", description: "What the place is called or serves")
    var text: String

    @Property(title: "Open Now", description: "Whether the place has to be open now")
    var openNow: Bool

    @Property(title: "Tab", description: "Where to show the result")
    var tab: TabEnum

    @Property(title: "Minimum Rating", description: "Fewest stars to accept, 1 to 5")
    var minimumRating: Int?

    @Property(title: "Maximum Distance", description: "Farthest distance to accept, in kilometers")
    var maximumDistance: Double?

    @Property(title: "Date", description: "The day of the visit")
    var date: Date?

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(text), \(minimumRating.map { "\($0)" } ?? "")")
    }

    init() {}

    var _dartValues: [String: any Sendable] {
        var dartValues: [String: any Sendable] = [
            "text": text,
            "openNow": openNow,
            "tab": tab.rawValue,
        ]
        if let minimumRating {
            dartValues["minimumRating"] = minimumRating
        }
        if let maximumDistance {
            dartValues["maximumDistance"] = maximumDistance
        }
        if let date {
            dartValues["date"] = ISO8601DateFormatter().string(from: date)
        }
        return dartValues
    }
}
#else
@available(iOS 17.0, *)
struct PlaceSearch: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Place Search"

    @Property(title: "Text")
    var text: String

    @Property(title: "Open Now")
    var openNow: Bool

    @Property(title: "Tab")
    var tab: TabEnum

    @Property(title: "Minimum Rating")
    var minimumRating: Int?

    @Property(title: "Maximum Distance")
    var maximumDistance: Double?

    @Property(title: "Date")
    var date: Date?

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(text), \(minimumRating.map { "\($0)" } ?? "")")
    }

    init() {}

    var _dartValues: [String: any Sendable] {
        var dartValues: [String: any Sendable] = [
            "text": text,
            "openNow": openNow,
            "tab": tab.rawValue,
        ]
        if let minimumRating {
            dartValues["minimumRating"] = minimumRating
        }
        if let maximumDistance {
            dartValues["maximumDistance"] = maximumDistance
        }
        if let date {
            dartValues["date"] = ISO8601DateFormatter().string(from: date)
        }
        return dartValues
    }
}
#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2) && !os(watchOS) && !os(tvOS)
@available(iOS 27.3, *)
@AppEntity(.generable)
struct DayRange: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Day Range"

    @Property(title: "From", description: "The first day")
    var from: Date

    @Property(title: "To", description: "The last day")
    var to: Date

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Day Range")
    }

    init() {}

    var _dartValues: [String: any Sendable] {
        return [
            "from": ISO8601DateFormatter().string(from: from),
            "to": ISO8601DateFormatter().string(from: to),
        ]
    }
}
#else
@available(iOS 17.0, *)
struct DayRange: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Day Range"

    @Property(title: "From")
    var from: Date

    @Property(title: "To")
    var to: Date

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Day Range")
    }

    init() {}

    var _dartValues: [String: any Sendable] {
        return [
            "from": ISO8601DateFormatter().string(from: from),
            "to": ISO8601DateFormatter().string(from: to),
        ]
    }
}
#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2) && !os(watchOS) && !os(tvOS)
@available(iOS 27.3, *)
@AppEntity(.generable)
struct Itinerary: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Itinerary"

    @Property(title: "Range", description: "The days to plan")
    var range: DayRange

    @Property(title: "Stops", description: "What to visit")
    var stops: [PlaceSearch]?

    @Property(title: "Tabs", description: "Where to show the result")
    var tabs: [TabEnum]

    @Property(title: "Days Off", description: "Days without a visit")
    var daysOff: [Date]?

    @Property(title: "Budgets", description: "The most to spend on each day, in yen")
    var budgets: [Int]

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Itinerary")
    }

    init() {}

    var _dartValues: [String: any Sendable] {
        var dartValues: [String: any Sendable] = [
            "range": range._dartValues,
            "tabs": tabs.map { $0.rawValue },
            "budgets": budgets,
        ]
        if let stops {
            dartValues["stops"] = stops.map { $0._dartValues }
        }
        if let daysOff {
            dartValues["daysOff"] = daysOff.map { ISO8601DateFormatter().string(from: $0) }
        }
        return dartValues
    }
}
#else
@available(iOS 17.0, *)
struct Itinerary: TransientAppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Itinerary"

    @Property(title: "Range")
    var range: DayRange

    @Property(title: "Stops")
    var stops: [PlaceSearch]?

    @Property(title: "Tabs")
    var tabs: [TabEnum]

    @Property(title: "Days Off")
    var daysOff: [Date]?

    @Property(title: "Budgets")
    var budgets: [Int]

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Itinerary")
    }

    init() {}

    var _dartValues: [String: any Sendable] {
        var dartValues: [String: any Sendable] = [
            "range": range._dartValues,
            "tabs": tabs.map { $0.rawValue },
            "budgets": budgets,
        ]
        if let stops {
            dartValues["stops"] = stops.map { $0._dartValues }
        }
        if let daysOff {
            dartValues["daysOff"] = daysOff.map { ISO8601DateFormatter().string(from: $0) }
        }
        return dartValues
    }
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
@UnionValue
enum SearchResult {
    case productResult(ProductEntity)
    case boardResult(BoardEntity)
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
extension ProductEntity {
    fileprivate static func _fromUnionDictionary(_ dict: [String: Any]) -> ProductEntity? {
        guard let id = dict["id"] as? String,
            let name = dict["name"] as? String else {
            return nil
        }
        let detail = dict["detail"] as? String
        let price = dict["price"] as? Double
        let stock = dict["stock"] as? Int
        let restock = DartDate.parse(dict["restock"])
        return ProductEntity(id: id, name: name, detail: detail ?? "", price: price ?? 0, stock: stock, restock: restock)
    }
}

@available(iOS 27.0, *)
extension BoardEntity {
    fileprivate static func _fromUnionDictionary(_ dict: [String: Any]) -> BoardEntity? {
        guard let id = dict["id"] as? String,
            let title = dict["title"] as? String else {
            return nil
        }
        let creationDate = DartDate.parse(dict["creationDate"])
        let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
        let body = dict["body"] as? String
        return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
    }
}

@available(iOS 27.0, *)
struct SearchResultValueQuery: IntentValueQuery {
    func values(for input: String) async throws -> [SearchResult] {
        let results = try await FlutterBridge.shared.queryValues(
            queryIdentifier: "com.example.app.SearchResult",
            input: ["query": input]
        )
        return results.compactMap { dict -> SearchResult? in
            switch dict["_type"] as? String {
            case "ProductResult":
                return ProductEntity._fromUnionDictionary(dict)
                    .map(SearchResult.productResult)
            case "BoardResult":
                return BoardEntity._fromUnionDictionary(dict)
                    .map(SearchResult.boardResult)
            default:
                return nil
            }
        }
    }
}
#endif

@available(iOS 17.0, *)
struct RenameBoardIntentSnippetView: View {
    let snippetTitle: String
    let rowValue0: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(snippetTitle)
                        .font(.headline)
                }
            }
            LabeledContent("Status") {
                Text(rowValue0)
            }
        }
        .padding()
    }
}

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
@AppIntent(schema: .whiteboard.updateBoard)
struct RenameBoardIntent: AppIntent, LongRunningIntent, CancellableIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }
    static var openAppWhenRun: Bool { true }
    static var title: LocalizedStringResource = "Rename Board"
    static var description: IntentDescription =
        IntentDescription("Renames a board")

    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @Parameter(title: "Board")
    var target: BoardEntity
    @Parameter(title: "Title")
    var title: String?
    @Parameter(title: "Note")
    var note: String?
    @Parameter(title: "Due")
    var due: Date?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let executionId = UUID().uuidString
        nonisolated(unsafe) let progressRef = progress
        await FlutterBridge.shared.beginExecution(
            executionId,
            progress: { completed, total in
                progressRef.totalUnitCount = total
                progressRef.completedUnitCount = completed
            },
            valueRequester: { [self] parameter in
                switch parameter {
                case "note":
                    return try await $note.requestValue()
                case "due":
                    return ISO8601DateFormatter().string(from: try await $due.requestValue())
                default:
                    return nil
                }
            }
        )
        defer { Task { await FlutterBridge.shared.endExecution(executionId) } }
        let snippetResult = try await performBackgroundTask {
            return try await FlutterBridge.shared.invoke(
                intent: "com.example.app.renameBoard",
                params: [
                    "target": target.id,
                    "title": title,
                    "note": note,
                    "due": due.map { ISO8601DateFormatter().string(from: $0) },
                    "_executionId": executionId
                ]
            )
        } onCancel: { reason in
            Task {
                await FlutterBridge.shared.reportCancellation(
                    executionId: executionId,
                    reason: String(describing: reason)
                )
            }
        }
        let snippetValues = snippetResult as? [String: Any] ?? [:]
        let snippetValue_title = snippetValues["title"].map { String(describing: $0) } ?? ""
        let snippetValue_status = snippetValues["status"].map { String(describing: $0) } ?? ""
        return .result(dialog: .init("Renamed to \(snippetValue_title)"), view: RenameBoardIntentSnippetView(snippetTitle: "\(snippetValue_title)", rowValue0: "\(snippetValue_status)"))
    }
}
#else
@available(iOS 18.4, *)
struct RenameBoardIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }
    static var openAppWhenRun: Bool { true }
    static var title: LocalizedStringResource = "Rename Board"
    static var description: IntentDescription =
        IntentDescription("Renames a board")

    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    @Parameter(title: "Board")
    var target: BoardEntity
    @Parameter(title: "Title")
    var title: String?
    @Parameter(title: "Note")
    var note: String?
    @Parameter(title: "Due")
    var due: Date?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let executionId = UUID().uuidString
        await FlutterBridge.shared.beginExecution(
            executionId,
            valueRequester: { [self] parameter in
                switch parameter {
                case "note":
                    return try await $note.requestValue()
                case "due":
                    return ISO8601DateFormatter().string(from: try await $due.requestValue())
                default:
                    return nil
                }
            }
        )
        defer { Task { await FlutterBridge.shared.endExecution(executionId) } }
        let snippetResult = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.renameBoard",
            params: [
                "target": target.id,
                "title": title,
                "note": note,
                "due": due.map { ISO8601DateFormatter().string(from: $0) },
                "_executionId": executionId
            ]
        )
        let snippetValues = snippetResult as? [String: Any] ?? [:]
        let snippetValue_title = snippetValues["title"].map { String(describing: $0) } ?? ""
        let snippetValue_status = snippetValues["status"].map { String(describing: $0) } ?? ""
        return .result(dialog: .init("Renamed to \(snippetValue_title)"), view: RenameBoardIntentSnippetView(snippetTitle: "\(snippetValue_title)", rowValue0: "\(snippetValue_status)"))
    }
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
@AppIntent(schema: .whiteboard.deleteBoard)
struct DeleteBoardsIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }
    static var openAppWhenRun: Bool { true }
    static var title: LocalizedStringResource = "Delete Boards"

    @Parameter(title: "Boards")
    var entities: [BoardEntity]

    @MainActor
    func perform() async throws -> some IntentResult {
        let entitiesIds: [String] = entities.map { $0.id }
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.deleteBoards",
            params: [
                "entities": entitiesIds
            ]
        )
        return .result()
    }
}
#else
@available(iOS 18.4, *)
struct DeleteBoardsIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }
    static var openAppWhenRun: Bool { true }
    static var title: LocalizedStringResource = "Delete Boards"

    @Parameter(title: "Boards")
    var entities: [BoardEntity]

    @MainActor
    func perform() async throws -> some IntentResult {
        let entitiesIds: [String] = entities.map { $0.id }
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.deleteBoards",
            params: [
                "entities": entitiesIds
            ]
        )
        return .result()
    }
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
struct ShowBoardIntent: AppIntent {
    static var title: LocalizedStringResource = "Show Board"

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }

    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Board")
    var board: BoardEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        var params: [String: Any] = [:]
        params["board"] = board.id

        AppIntentsPlugin.setPendingAction(
            identifier: "com.example.app.showBoard",
            params: params
        )
        return .result()
    }
}
#else
@available(iOS 18.4, *)
struct ShowBoardIntent: AppIntent {
    static var title: LocalizedStringResource = "Show Board"

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }

    static var openAppWhenRun: Bool { true }

    @Parameter(title: "Board")
    var board: BoardEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        var params: [String: Any] = [:]
        params["board"] = board.id

        AppIntentsPlugin.setPendingAction(
            identifier: "com.example.app.showBoard",
            params: params
        )
        return .result()
    }
}
#endif

@available(iOS 17.0, *)
struct AnnounceTaskIntentSnippetView: View {
    let snippetTitle: String
    let snippetSubtitle: String
    let rowValue0: String
    let rowValue1: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(snippetTitle)
                        .font(.headline)
                    Text(snippetSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            LabeledContent("Due") {
                Text(rowValue0)
            }
            LabeledContent("List") {
                Text(rowValue1)
            }
        }
        .padding()
    }
}

@available(iOS 17.0, *)
struct AnnounceTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Announce Task"

    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Title")
    var title: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let snippetResult = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.announceTask",
            params: [
                "title": title
            ]
        )
        let snippetValues = snippetResult as? [String: Any] ?? [:]
        let snippetValue_listName = snippetValues["listName"].map { String(describing: $0) } ?? ""
        let snippetValue_dueDate = snippetValues["dueDate"].map { String(describing: $0) } ?? ""
        let dialog: IntentDialog
        if #available(iOS 17.2, *) {
            dialog = IntentDialog(full: "I created the task \(title)", supporting: "Task created", systemImageName: "checkmark.circle")
        } else {
            dialog = IntentDialog(full: "I created the task \(title)", supporting: "Task created")
        }
        return .result(dialog: dialog, view: AnnounceTaskIntentSnippetView(snippetTitle: "\(title)", snippetSubtitle: "Saved to \(snippetValue_listName)", rowValue0: "\(snippetValue_dueDate)", rowValue1: "Inbox"))
    }
}

@available(iOS 17.0, *)
struct QuickActionIntent: AppIntent {
    static var title: LocalizedStringResource = "Quick Action"

    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }

    static var openAppWhenRun: Bool { true }

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invokeNative(
            intent: "com.example.app.quickAction",
            params: [:]
        )
        return .result()
    }
}

@available(iOS 17.0, *)
struct PlayMovieIntent: AppIntent {
    static var title: LocalizedStringResource = "Play Movie"

    @Parameter(title: "Movie")
    var movie: MovieEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.playMovie",
            params: [
                "movie": movie.id
            ]
        )
        return .result()
    }
}

@available(iOS 17.0, *)
struct LookUpTaskIntent: AppIntent {
    static var title: LocalizedStringResource = "Look Up Task"
    static var description: IntentDescription =
        IntentDescription(
            "Finds a task by its title",
            searchKeywords: ["todo", "reminder"]
        )

    @Parameter(title: "Title")
    var title: String

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.lookUpTask",
            params: [
                "title": title
            ]
        )
        return .result()
    }
}

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2) && !os(watchOS) && !os(tvOS)
@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension LookUpTaskIntent: ToolIntent {}
#endif

@available(iOS 17.0, *)
struct AddToWatchListIntent: AppIntent {
    static var title: LocalizedStringResource = "Add to Watch List"

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.addToWatchList",
            params: [:]
        )
        return .result()
    }
}

#if APP_INTENTS_WWDC26
@available(iOS 17.0, *)
/// Registers the intent donator for AddToWatchListIntent.
/// Call this once at startup (e.g. in AppDelegate).
func registerAddToWatchListIntentDonator() {
    Task {
        await FlutterBridge.shared.registerIntentDonator(
            intentIdentifier: "com.example.app.addToWatchList"
        ) { params in
            let intent = AddToWatchListIntent()
            _ = try? await intent.donate()
        }
    }
}
#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
@available(iOS 27.3, *)
struct VisitPlaceIntent: AppIntent {
    static var title: LocalizedStringResource = "Visit Place"
    static var description: IntentDescription =
        IntentDescription("Marks a place as visited")

    @Parameter(title: "Place", description: "The place the person visited")
    var place: PlaceEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.visitPlace",
            params: [
                "place": place.id
            ]
        )
        return .result()
    }
}
#else
@available(iOS 17.0, *)
struct VisitPlaceIntent: AppIntent {
    static var title: LocalizedStringResource = "Visit Place"
    static var description: IntentDescription =
        IntentDescription("Marks a place as visited")

    @Parameter(title: "Place", description: "The place the person visited")
    var place: PlaceEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.visitPlace",
            params: [
                "place": place.id
            ]
        )
        return .result()
    }
}
#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2) && !os(watchOS) && !os(tvOS)
@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension VisitPlaceIntent: ToolIntent {}
#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2) && !os(watchOS) && !os(tvOS)
@available(iOS 27.3, *)
struct SearchPlacesIntent: AppIntent {
    static var title: LocalizedStringResource = "Search Places"
    static var description: IntentDescription =
        IntentDescription("Finds places that match what the person asked for")

    @Parameter(title: "Search")
    var search: PlaceSearch
    @Parameter(title: "Days")
    var days: DayRange?
    @Parameter(title: "Itinerary")
    var itinerary: Itinerary?

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.searchPlaces",
            params: [
                "search": search._dartValues,
                "days": days?._dartValues,
                "itinerary": itinerary?._dartValues
            ]
        )
        return .result()
    }
}
#else
@available(iOS 17.0, *)
struct SearchPlacesIntent: AppIntent {
    static var title: LocalizedStringResource = "Search Places"
    static var description: IntentDescription =
        IntentDescription("Finds places that match what the person asked for")

    @Parameter(title: "Search")
    var search: PlaceSearch
    @Parameter(title: "Days")
    var days: DayRange?
    @Parameter(title: "Itinerary")
    var itinerary: Itinerary?

    @MainActor
    func perform() async throws -> some IntentResult {
        let _ = try await FlutterBridge.shared.invoke(
            intent: "com.example.app.searchPlaces",
            params: [
                "search": search._dartValues,
                "days": days?._dartValues,
                "itinerary": itinerary?._dartValues
            ]
        )
        return .result()
    }
}
#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2) && !os(watchOS) && !os(tvOS)
@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)
extension SearchPlacesIntent: ToolIntent {}
#endif

@available(iOS 17.0, *)
struct ProductEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Product")

    static var defaultQuery = ProductEntityQuery()

    var id: String
    var name: String
    var detail: String
    @Property(title: "Price")
    var price: Double
    @Property(title: "Stock")
    var stock: Int?
    @Property(title: "Restock")
    var restock: Date?

    init(id: String, name: String, detail: String, price: Double = 0, stock: Int? = nil, restock: Date? = nil) {
        self.id = id
        self.name = name
        self.detail = detail
        self.price = price
        self.stock = stock
        self.restock = restock
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)", subtitle: "\(detail)")
    }
}

@available(iOS 17.0, *)
struct ProductEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ProductEntity] {
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.ProductEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let detail = dict["detail"] as? String
            let price = dict["price"] as? Double
            let stock = dict["stock"] as? Int
            let restock = DartDate.parse(dict["restock"])
            return ProductEntity(id: id, name: name, detail: detail ?? "", price: price ?? 0, stock: stock, restock: restock)
        }
    }

    func suggestedEntities() async throws -> [ProductEntity] {
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.ProductEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let detail = dict["detail"] as? String
            let price = dict["price"] as? Double
            let stock = dict["stock"] as? Int
            let restock = DartDate.parse(dict["restock"])
            return ProductEntity(id: id, name: name, detail: detail ?? "", price: price ?? 0, stock: stock, restock: restock)
        }
    }
}


@available(iOS 26.0, *)
struct ProductEntityValueQuery: IntentValueQuery {
    func values(for input: String) async throws -> [ProductEntity] {
        let results = try await FlutterBridge.shared.queryValues(
            queryIdentifier: "com.example.app.ProductEntity",
            input: ["query": input]
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let detail = dict["detail"] as? String
            let price = dict["price"] as? Double
            let stock = dict["stock"] as? Int
            let restock = DartDate.parse(dict["restock"])
            return ProductEntity(id: id, name: name, detail: detail ?? "", price: price ?? 0, stock: stock, restock: restock)
        }
    }
}

#if APP_INTENTS_WWDC26
import CoreTransferable

@available(iOS 27.0, *)
extension ProductEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ValueRepresentation(
            exporting: { (entity: ProductEntity) -> IntentPerson in
                return IntentPerson(
                    identifier: .applicationDefined(entity.id),
                    name: .displayName(entity.name),
                    handle: nil
                )
            },
            importing: { (value: IntentPerson) -> ProductEntity in
                var input: [String: Any] = ["kind": "person"]
                switch value.identifier {
                case .contact(let identifier):
                    input["identifierKind"] = "contact"
                    input["identifier"] = identifier
                case .applicationDefined(let identifier):
                    input["identifierKind"] = "applicationDefined"
                    input["identifier"] = identifier
                case .unknown:
                    input["identifierKind"] = "unknown"
                @unknown default:
                    input["identifierKind"] = "unknown"
                }
                switch value.name {
                case .displayName(let displayName):
                    input["displayName"] = displayName
                case .components(let components):
                    var nameParts: [String: String] = [:]
                    if let part = components.givenName {
                        nameParts["givenName"] = part
                    }
                    if let part = components.familyName {
                        nameParts["familyName"] = part
                    }
                    if let part = components.middleName {
                        nameParts["middleName"] = part
                    }
                    if let part = components.namePrefix {
                        nameParts["namePrefix"] = part
                    }
                    if let part = components.nameSuffix {
                        nameParts["nameSuffix"] = part
                    }
                    if let part = components.nickname {
                        nameParts["nickname"] = part
                    }
                    input["nameComponents"] = nameParts
                case .unknown:
                    break
                @unknown default:
                    break
                }
                if let handle = value.handle {
                    switch handle.value {
                    case .phoneNumber(let handleValue):
                        input["handleKind"] = "phoneNumber"
                        input["handle"] = handleValue
                    case .emailAddress(let handleValue):
                        input["handleKind"] = "emailAddress"
                        input["handle"] = handleValue
                    case .applicationDefined(let handleValue):
                        input["handleKind"] = "applicationDefined"
                        input["handle"] = handleValue
                    @unknown default:
                        break
                    }
                }
                let results = try await FlutterBridge.shared.queryValues(
                    queryIdentifier: "com.example.app.ProductEntity#import",
                    input: input
                )
                let matches: [ProductEntity] = results.compactMap { dict in
                    guard let id = dict["id"] as? String,
                        let name = dict["name"] as? String else {
                        return nil
                    }
                    let detail = dict["detail"] as? String
                    let price = dict["price"] as? Double
                    let stock = dict["stock"] as? Int
                    let restock = DartDate.parse(dict["restock"])
                    return ProductEntity(id: id, name: name, detail: detail ?? "", price: price ?? 0, stock: stock, restock: restock)
                }
                guard let match = matches.first else {
                    throw AppIntentError.custom(
                        code: "IMPORT_FAILED",
                        message: "No ProductEntity matches the imported value"
                    )
                }
                return match
            }
        )
    }
}
#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
@available(iOS 17.0, *)
struct ProductEntitySnippetView: View {
    let snippetTitle: String
    let rowValue0: String
    let rowValue1: String
    let rowValue2: String
    let rowValue3: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(snippetTitle)
                        .font(.headline)
                }
            }
            LabeledContent("Detail") {
                Text(rowValue0)
            }
            LabeledContent("Price") {
                Text(rowValue1)
            }
            LabeledContent("Stock") {
                Text(rowValue2)
            }
            LabeledContent("Restock") {
                Text(rowValue3)
            }
        }
        .padding()
    }
}

@available(iOS 27.3, *)
extension ProductEntity: SnippetRepresentableEntity {
    static var snippet: some EntitySnippetContent<ProductEntity> {
        CardSnippet(supportedFamilies: [.standard]) { entity, _ in
            ProductEntitySnippetView(
                snippetTitle: "\(entity.name)",
                rowValue0: "\(entity.detail)",
                rowValue1: "\(entity.price.formatted())",
                rowValue2: "\(entity.stock.map(String.init) ?? "")",
                rowValue3: "\(entity.restock?.formatted() ?? "")"
            )
        }
    }
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
/// The id is already stable across devices, so no extra members are needed.
extension ProductEntity: SyncableEntity {}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
/// Registers the RelevantEntities donator for ProductEntity.
/// Call this once at startup (e.g. in AppDelegate).
func registerProductEntityRelevantEntitiesDonator() {
    Task {
        await FlutterBridge.shared.registerRelevantEntitiesDonator(
            entityIdentifier: "com.example.app.ProductEntity"
        ) { operation, dicts, context in
            let entities: [ProductEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let detail = dict["detail"] as? String
            let price = dict["price"] as? Double
            let stock = dict["stock"] as? Int
            let restock = DartDate.parse(dict["restock"])
            return ProductEntity(id: id, name: name, detail: detail ?? "", price: price ?? 0, stock: stock, restock: restock)
            }
            let entityContext = ProductEntity._relevantContext(context)
            switch operation {
            case "remove":
                if context == nil {
                    try await RelevantEntities.shared.removeEntities(entities)
                } else {
                    try await RelevantEntities.shared.removeEntities(entities, from: entityContext)
                }
            case "removeAll":
                if context == nil {
                    try await RelevantEntities.shared.removeAllEntities()
                } else {
                    try await RelevantEntities.shared.removeAllEntities(for: entityContext)
                }
            default:
                try await RelevantEntities.shared.updateEntities(entities, for: entityContext)
            }
        }
    }
}

@available(iOS 27.0, *)
extension ProductEntity {
    /// Maps an opaque context token from Dart to an AppEntityContext.
    static func _relevantContext(_ token: String?) -> AppEntityContext {
        switch token {
         case "audio.nowPlaying": return .audio(.nowPlaying)
         // Unknown/nil tokens fall back to now-playing (only context in the MVP).
         default: return .audio(.nowPlaying)
        }
    }
}
#endif
#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
@AppEntity(schema: .whiteboard.board)
struct BoardEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Board")

    static var defaultQuery = BoardEntityQuery()

    var id: String
    var title: String
    @Property(title: "Created")
    var creationDate: Date
    @Property(title: "Modified")
    var lastModificationDate: Date
    @Property(title: "Body", indexingKey: \.contentDescription)
    var body: String?

    init(id: String, title: String, creationDate: Date = Date(), lastModificationDate: Date = Date(), body: String? = nil) {
        self.id = id
        self.title = title
        self.creationDate = creationDate
        self.lastModificationDate = lastModificationDate
        self.body = body
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(title)")
    }
}

@available(iOS 27.0, *)
struct BoardEntityQuery: EntityQuery {
    /// App Group UserDefaults key written from Dart via setCachedValue.
    static let cacheKey = "app_intents.entities.com.example.app.BoardEntity"

    func entities(for identifiers: [String]) async throws -> [BoardEntity] {
        if let cached = Self._readCachedEntities() {
            let filtered = cached.filter { identifiers.contains($0.id) }
            if !filtered.isEmpty {
                return filtered
            }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.BoardEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
    }

    func suggestedEntities() async throws -> [BoardEntity] {
        if let cached = Self._readCachedEntities(), !cached.isEmpty {
            return cached
        }
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.BoardEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
    }

    /// Reads cached entities from App Group UserDefaults.
    /// Accepts either a JSON string payload or a pre-decoded array of maps.
    private static func _readCachedEntities() -> [BoardEntity]? {
        guard let raw = AppIntentsPlugin.getCached(forKey: cacheKey) else {
            return nil
        }
        let dicts: [[String: Any]]
        if let array = raw as? [[String: Any]] {
            dicts = array
        } else if let jsonString = raw as? String,
                let data = jsonString.data(using: .utf8),
                let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            dicts = parsed
        } else {
            return nil
        }
        let entities: [BoardEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
        return entities
    }
}

@available(iOS 27.0, *)
extension BoardEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.displayName = title
        return attributes
    }
}

#else
@available(iOS 18.4, *)
struct BoardEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Board")

    static var defaultQuery = BoardEntityQuery()

    var id: String
    var title: String
    @Property(title: "Created")
    var creationDate: Date
    @Property(title: "Modified")
    var lastModificationDate: Date
    @Property(title: "Body", indexingKey: \.contentDescription)
    var body: String?

    init(id: String, title: String, creationDate: Date = Date(), lastModificationDate: Date = Date(), body: String? = nil) {
        self.id = id
        self.title = title
        self.creationDate = creationDate
        self.lastModificationDate = lastModificationDate
        self.body = body
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(title)")
    }
}

@available(iOS 18.4, *)
struct BoardEntityQuery: EntityQuery {
    /// App Group UserDefaults key written from Dart via setCachedValue.
    static let cacheKey = "app_intents.entities.com.example.app.BoardEntity"

    func entities(for identifiers: [String]) async throws -> [BoardEntity] {
        if let cached = Self._readCachedEntities() {
            let filtered = cached.filter { identifiers.contains($0.id) }
            if !filtered.isEmpty {
                return filtered
            }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.BoardEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
    }

    func suggestedEntities() async throws -> [BoardEntity] {
        if let cached = Self._readCachedEntities(), !cached.isEmpty {
            return cached
        }
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.BoardEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
    }

    /// Reads cached entities from App Group UserDefaults.
    /// Accepts either a JSON string payload or a pre-decoded array of maps.
    private static func _readCachedEntities() -> [BoardEntity]? {
        guard let raw = AppIntentsPlugin.getCached(forKey: cacheKey) else {
            return nil
        }
        let dicts: [[String: Any]]
        if let array = raw as? [[String: Any]] {
            dicts = array
        } else if let jsonString = raw as? String,
                let data = jsonString.data(using: .utf8),
                let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            dicts = parsed
        } else {
            return nil
        }
        let entities: [BoardEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
        return entities
    }
}

@available(iOS 26.0, *)
extension BoardEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.displayName = title
        return attributes
    }
}

#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
extension BoardEntity: OwnershipProvidingEntity {
    var ownership: EntityOwnership { .shared }
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
struct BoardEntityValueQuery: IntentValueQuery {
    func values(for input: String) async throws -> [BoardEntity] {
        let results = try await FlutterBridge.shared.queryValues(
            queryIdentifier: "com.example.app.BoardEntity",
            input: ["query": input]
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
    }
}
#else
@available(iOS 26.0, *)
struct BoardEntityValueQuery: IntentValueQuery {
    func values(for input: String) async throws -> [BoardEntity] {
        let results = try await FlutterBridge.shared.queryValues(
            queryIdentifier: "com.example.app.BoardEntity",
            input: ["query": input]
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let title = dict["title"] as? String else {
                return nil
            }
            let creationDate = DartDate.parse(dict["creationDate"])
            let lastModificationDate = DartDate.parse(dict["lastModificationDate"])
            let body = dict["body"] as? String
            return BoardEntity(id: id, title: title, creationDate: creationDate ?? Date(), lastModificationDate: lastModificationDate ?? Date(), body: body)
        }
    }
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
extension BoardEntityQuery: IndexedEntityQuery {
    func reindexEntities(
        for identifiers: [String],
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await entities(for: identifiers)
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }

    func reindexAllEntities(
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await suggestedEntities()
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }
}
#endif
@available(iOS 17.0, *)
struct StoreEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Store")

    static var defaultQuery = StoreEntityQuery()

    var id: String
    var name: String
    var latitude: Double?
    var longitude: Double?
    var address: String

    init(id: String, name: String, latitude: Double? = nil, longitude: Double? = nil, address: String = "") {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.address = address
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 17.0, *)
struct StoreEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [StoreEntity] {
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.StoreEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let latitude = dict["latitude"] as? Double
            let longitude = dict["longitude"] as? Double
            let address = dict["address"] as? String
            return StoreEntity(id: id, name: name, latitude: latitude, longitude: longitude, address: address ?? "")
        }
    }

    func suggestedEntities() async throws -> [StoreEntity] {
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.StoreEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let latitude = dict["latitude"] as? Double
            let longitude = dict["longitude"] as? Double
            let address = dict["address"] as? String
            return StoreEntity(id: id, name: name, latitude: latitude, longitude: longitude, address: address ?? "")
        }
    }
}


#if APP_INTENTS_WWDC26
import CoreTransferable
import CoreLocation
import GeoToolbox

@available(iOS 27.0, *)
extension StoreEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ValueRepresentation(
            exporting: { (entity: StoreEntity) -> PlaceDescriptor in
                var representations: [PlaceDescriptor.PlaceRepresentation] = []
                let latitudeValue: Double? = entity.latitude
                let longitudeValue: Double? = entity.longitude
                if let latitude = latitudeValue, let longitude = longitudeValue {
                    representations.append(
                        .coordinate(CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
                    )
                }
                let addressValue: String? = entity.address
                if let address = addressValue, !address.isEmpty {
                    representations.append(.address(address))
                }
                guard !representations.isEmpty else {
                    throw AppIntentError.custom(
                        code: "EXPORT_UNAVAILABLE",
                        message: "StoreEntity has no location to export as a place"
                    )
                }
                return PlaceDescriptor(
                    representations: representations,
                    commonName: entity.name
                )
            },
            importing: { (value: PlaceDescriptor) -> StoreEntity in
                var input: [String: Any] = ["kind": "place"]
                if let commonName = value.commonName {
                    input["commonName"] = commonName
                }
                if let address = value.address {
                    input["address"] = address
                }
                if let coordinate = value.coordinate {
                    input["latitude"] = coordinate.latitude
                    input["longitude"] = coordinate.longitude
                }
                let results = try await FlutterBridge.shared.queryValues(
                    queryIdentifier: "com.example.app.StoreEntity#import",
                    input: input
                )
                let matches: [StoreEntity] = results.compactMap { dict in
                    guard let id = dict["id"] as? String,
                        let name = dict["name"] as? String else {
                        return nil
                    }
                    let latitude = dict["latitude"] as? Double
                    let longitude = dict["longitude"] as? Double
                    let address = dict["address"] as? String
                    return StoreEntity(id: id, name: name, latitude: latitude, longitude: longitude, address: address ?? "")
                }
                guard let match = matches.first else {
                    throw AppIntentError.custom(
                        code: "IMPORT_FAILED",
                        message: "No StoreEntity matches the imported value"
                    )
                }
                return match
            }
        )
    }
}
#endif
#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
struct DeviceEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Device")

    static var defaultQuery = DeviceEntityQuery()

    var id: SyncableEntityIdentifier<String, String>
    var name: String
    var serverId: String

    init(id: SyncableEntityIdentifier<String, String>, name: String, serverId: String = "") {
        self.id = id
        self.name = name
        self.serverId = serverId
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 27.0, *)
struct DeviceEntityQuery: EntityQuery {
    func entities(for identifiers: [SyncableEntityIdentifier<String, String>]) async throws -> [DeviceEntity] {
        let identifierStrings = identifiers.flatMap { pair in
            [pair.local, pair.stable].compactMap { $0 }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.DeviceEntity",
            identifiers: identifierStrings
        )
        return results.compactMap { dict in
            guard let id = dict["localId"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return DeviceEntity(id: SyncableEntityIdentifier(local: id, stable: serverId ?? id), name: name, serverId: serverId ?? "")
        }
    }

    func suggestedEntities() async throws -> [DeviceEntity] {
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.DeviceEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["localId"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return DeviceEntity(id: SyncableEntityIdentifier(local: id, stable: serverId ?? id), name: name, serverId: serverId ?? "")
        }
    }
}

#else
@available(iOS 17.0, *)
struct DeviceEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Device")

    static var defaultQuery = DeviceEntityQuery()

    var id: String
    var name: String
    var serverId: String

    init(id: String, name: String, serverId: String = "") {
        self.id = id
        self.name = name
        self.serverId = serverId
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 17.0, *)
struct DeviceEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [DeviceEntity] {
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.DeviceEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["localId"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return DeviceEntity(id: id, name: name, serverId: serverId ?? "")
        }
    }

    func suggestedEntities() async throws -> [DeviceEntity] {
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.DeviceEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["localId"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return DeviceEntity(id: id, name: name, serverId: serverId ?? "")
        }
    }
}

#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
/// The id is already stable across devices, so no extra members are needed.
extension DeviceEntity: SyncableEntity {}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
/// Registers the RelevantEntities donator for DeviceEntity.
/// Call this once at startup (e.g. in AppDelegate).
func registerDeviceEntityRelevantEntitiesDonator() {
    Task {
        await FlutterBridge.shared.registerRelevantEntitiesDonator(
            entityIdentifier: "com.example.app.DeviceEntity"
        ) { operation, dicts, context in
            let entities: [DeviceEntity] = dicts.compactMap { dict in
            guard let id = dict["localId"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return DeviceEntity(id: SyncableEntityIdentifier(local: id, stable: serverId ?? id), name: name, serverId: serverId ?? "")
            }
            let entityContext = DeviceEntity._relevantContext(context)
            switch operation {
            case "remove":
                if context == nil {
                    try await RelevantEntities.shared.removeEntities(entities)
                } else {
                    try await RelevantEntities.shared.removeEntities(entities, from: entityContext)
                }
            case "removeAll":
                if context == nil {
                    try await RelevantEntities.shared.removeAllEntities()
                } else {
                    try await RelevantEntities.shared.removeAllEntities(for: entityContext)
                }
            default:
                try await RelevantEntities.shared.updateEntities(entities, for: entityContext)
            }
        }
    }
}

@available(iOS 27.0, *)
extension DeviceEntity {
    /// Maps an opaque context token from Dart to an AppEntityContext.
    static func _relevantContext(_ token: String?) -> AppEntityContext {
        switch token {
         case "audio.nowPlaying": return .audio(.nowPlaying)
         // Unknown/nil tokens fall back to now-playing (only context in the MVP).
         default: return .audio(.nowPlaying)
        }
    }
}
#endif
@available(iOS 17.0, *)
struct TeamEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Team")

    static var defaultQuery = TeamEntityQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)", image: .init(systemName: "person.2"))
    }
}

@available(iOS 17.0, *)
struct TeamEntityQuery: EntityQuery {
    /// App Group UserDefaults key written from Dart via setCachedValue.
    static let cacheKey = "app_intents.entities.com.example.app.TeamEntity"

    func entities(for identifiers: [String]) async throws -> [TeamEntity] {
        if let cached = Self._readCachedEntities() {
            let filtered = cached.filter { identifiers.contains($0.id) }
            if !filtered.isEmpty {
                return filtered
            }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.TeamEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            return TeamEntity(id: id, name: name)
        }
    }

    /// Each suggested entity becomes an App Shortcut, so the list is capped.
    static let suggestedLimit = 10

    func suggestedEntities() async throws -> [TeamEntity] {
        Array(try await completeEntities().prefix(Self.suggestedLimit))
    }

    /// Every entity, uncapped. Backs `allEntities()` and the picker.
    func completeEntities() async throws -> [TeamEntity] {
        if let cached = Self._readCachedEntities(), !cached.isEmpty {
            return cached
        }
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.TeamEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            return TeamEntity(id: id, name: name)
        }
    }

    /// Reads cached entities from App Group UserDefaults.
    /// Accepts either a JSON string payload or a pre-decoded array of maps.
    private static func _readCachedEntities() -> [TeamEntity]? {
        guard let raw = AppIntentsPlugin.getCached(forKey: cacheKey) else {
            return nil
        }
        let dicts: [[String: Any]]
        if let array = raw as? [[String: Any]] {
            dicts = array
        } else if let jsonString = raw as? String,
                let data = jsonString.data(using: .utf8),
                let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            dicts = parsed
        } else {
            return nil
        }
        let entities: [TeamEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            return TeamEntity(id: id, name: name)
        }
        return entities
    }
}

@available(iOS 17.0, *)
extension TeamEntityQuery: EnumerableEntityQuery {
    func allEntities() async throws -> [TeamEntity] {
        try await completeEntities()
    }
}

@available(iOS 26.0, *)
extension TeamEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.displayName = name
        return attributes
    }
}


#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
extension TeamEntityQuery: IndexedEntityQuery {
    func reindexEntities(
        for identifiers: [String],
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await entities(for: identifiers)
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }

    func reindexAllEntities(
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await completeEntities()
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }
}
#endif
@available(iOS 17.0, *)
struct MovieEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Movie")

    static var defaultQuery = MovieEntityQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 17.0, *)
struct MovieEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [MovieEntity] {
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.MovieEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            return MovieEntity(id: id, name: name)
        }
    }

    func suggestedEntities() async throws -> [MovieEntity] {
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.MovieEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            return MovieEntity(id: id, name: name)
        }
    }
}

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
struct ShowEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Show")

    static var defaultQuery = ShowEntityQuery()

    var id: SyncableEntityIdentifier<String, String>
    var name: String
    var serverId: String

    init(id: SyncableEntityIdentifier<String, String>, name: String, serverId: String = "") {
        self.id = id
        self.name = name
        self.serverId = serverId
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 27.0, *)
struct ShowEntityQuery: EntityQuery {
    /// App Group UserDefaults key written from Dart via setCachedValue.
    static let cacheKey = "app_intents.entities.com.example.app.ShowEntity"

    func entities(for identifiers: [SyncableEntityIdentifier<String, String>]) async throws -> [ShowEntity] {
        let identifierStrings = identifiers.flatMap { pair in
            [pair.local, pair.stable].compactMap { $0 }
        }
        if let cached = Self._readCachedEntities() {
            let filtered = cached.filter { identifierStrings.contains($0.id.local ?? "") || identifierStrings.contains($0.id.stable ?? "") }
            if !filtered.isEmpty {
                return filtered
            }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.ShowEntity",
            identifiers: identifierStrings
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return ShowEntity(id: SyncableEntityIdentifier(local: id, stable: serverId ?? id), name: name, serverId: serverId ?? "")
        }
    }

    func suggestedEntities() async throws -> [ShowEntity] {
        if let cached = Self._readCachedEntities(), !cached.isEmpty {
            return cached
        }
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.ShowEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return ShowEntity(id: SyncableEntityIdentifier(local: id, stable: serverId ?? id), name: name, serverId: serverId ?? "")
        }
    }

    /// Reads cached entities from App Group UserDefaults.
    /// Accepts either a JSON string payload or a pre-decoded array of maps.
    private static func _readCachedEntities() -> [ShowEntity]? {
        guard let raw = AppIntentsPlugin.getCached(forKey: cacheKey) else {
            return nil
        }
        let dicts: [[String: Any]]
        if let array = raw as? [[String: Any]] {
            dicts = array
        } else if let jsonString = raw as? String,
                let data = jsonString.data(using: .utf8),
                let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            dicts = parsed
        } else {
            return nil
        }
        let entities: [ShowEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return ShowEntity(id: SyncableEntityIdentifier(local: id, stable: serverId ?? id), name: name, serverId: serverId ?? "")
        }
        return entities
    }
}

@available(iOS 27.0, *)
extension ShowEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.displayName = name
        return attributes
    }
}

#else
@available(iOS 17.0, *)
struct ShowEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Show")

    static var defaultQuery = ShowEntityQuery()

    var id: String
    var name: String
    var serverId: String

    init(id: String, name: String, serverId: String = "") {
        self.id = id
        self.name = name
        self.serverId = serverId
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 17.0, *)
struct ShowEntityQuery: EntityQuery {
    /// App Group UserDefaults key written from Dart via setCachedValue.
    static let cacheKey = "app_intents.entities.com.example.app.ShowEntity"

    func entities(for identifiers: [String]) async throws -> [ShowEntity] {
        if let cached = Self._readCachedEntities() {
            let filtered = cached.filter { identifiers.contains($0.id) }
            if !filtered.isEmpty {
                return filtered
            }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.ShowEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return ShowEntity(id: id, name: name, serverId: serverId ?? "")
        }
    }

    func suggestedEntities() async throws -> [ShowEntity] {
        if let cached = Self._readCachedEntities(), !cached.isEmpty {
            return cached
        }
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.ShowEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return ShowEntity(id: id, name: name, serverId: serverId ?? "")
        }
    }

    /// Reads cached entities from App Group UserDefaults.
    /// Accepts either a JSON string payload or a pre-decoded array of maps.
    private static func _readCachedEntities() -> [ShowEntity]? {
        guard let raw = AppIntentsPlugin.getCached(forKey: cacheKey) else {
            return nil
        }
        let dicts: [[String: Any]]
        if let array = raw as? [[String: Any]] {
            dicts = array
        } else if let jsonString = raw as? String,
                let data = jsonString.data(using: .utf8),
                let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            dicts = parsed
        } else {
            return nil
        }
        let entities: [ShowEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return ShowEntity(id: id, name: name, serverId: serverId ?? "")
        }
        return entities
    }
}

@available(iOS 26.0, *)
extension ShowEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.displayName = name
        return attributes
    }
}

#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
/// The id is already stable across devices, so no extra members are needed.
extension ShowEntity: SyncableEntity {}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
extension ShowEntityQuery: IndexedEntityQuery {
    func reindexEntities(
        for identifiers: [SyncableEntityIdentifier<String, String>],
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await entities(for: identifiers)
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }

    func reindexAllEntities(
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await suggestedEntities()
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }
}
#endif

#if APP_INTENTS_WWDC26
@available(iOS 27.0, *)
/// Registers the RelevantEntities donator for ShowEntity.
/// Call this once at startup (e.g. in AppDelegate).
func registerShowEntityRelevantEntitiesDonator() {
    Task {
        await FlutterBridge.shared.registerRelevantEntitiesDonator(
            entityIdentifier: "com.example.app.ShowEntity"
        ) { operation, dicts, context in
            let entities: [ShowEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let serverId = dict["serverId"] as? String
            return ShowEntity(id: SyncableEntityIdentifier(local: id, stable: serverId ?? id), name: name, serverId: serverId ?? "")
            }
            let entityContext = ShowEntity._relevantContext(context)
            switch operation {
            case "remove":
                if context == nil {
                    try await RelevantEntities.shared.removeEntities(entities)
                } else {
                    try await RelevantEntities.shared.removeEntities(entities, from: entityContext)
                }
            case "removeAll":
                if context == nil {
                    try await RelevantEntities.shared.removeAllEntities()
                } else {
                    try await RelevantEntities.shared.removeAllEntities(for: entityContext)
                }
            default:
                try await RelevantEntities.shared.updateEntities(entities, for: entityContext)
            }
        }
    }
}

@available(iOS 27.0, *)
extension ShowEntity {
    /// Maps an opaque context token from Dart to an AppEntityContext.
    static func _relevantContext(_ token: String?) -> AppEntityContext {
        switch token {
         case "audio.nowPlaying": return .audio(.nowPlaying)
         // Unknown/nil tokens fall back to now-playing (only context in the MVP).
         default: return .audio(.nowPlaying)
        }
    }
}
#endif
#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
@available(iOS 27.3, *)
struct PlaceEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Place")

    static var defaultQuery = PlaceEntityQuery()

    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    var id: String
    @Property(title: "Name", description: "What the person calls the place")
    var name: String
    @Property(title: "Rating", description: "Stars from 1 to 5")
    var rating: Int

    init(id: String, name: String, rating: Int = 0) {
        self.id = id
        self.name = name
        self.rating = rating
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 27.3, *)
struct PlaceEntityQuery: EntityQuery {
    /// App Group UserDefaults key written from Dart via setCachedValue.
    static let cacheKey = "app_intents.entities.com.example.app.PlaceEntity"

    func entities(for identifiers: [String]) async throws -> [PlaceEntity] {
        if let cached = Self._readCachedEntities() {
            let filtered = cached.filter { identifiers.contains($0.id) }
            if !filtered.isEmpty {
                return filtered
            }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.PlaceEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let rating = dict["rating"] as? Int
            return PlaceEntity(id: id, name: name, rating: rating ?? 0)
        }
    }

    func suggestedEntities() async throws -> [PlaceEntity] {
        if let cached = Self._readCachedEntities(), !cached.isEmpty {
            return cached
        }
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.PlaceEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let rating = dict["rating"] as? Int
            return PlaceEntity(id: id, name: name, rating: rating ?? 0)
        }
    }

    /// Reads cached entities from App Group UserDefaults.
    /// Accepts either a JSON string payload or a pre-decoded array of maps.
    private static func _readCachedEntities() -> [PlaceEntity]? {
        guard let raw = AppIntentsPlugin.getCached(forKey: cacheKey) else {
            return nil
        }
        let dicts: [[String: Any]]
        if let array = raw as? [[String: Any]] {
            dicts = array
        } else if let jsonString = raw as? String,
                let data = jsonString.data(using: .utf8),
                let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            dicts = parsed
        } else {
            return nil
        }
        let entities: [PlaceEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let rating = dict["rating"] as? Int
            return PlaceEntity(id: id, name: name, rating: rating ?? 0)
        }
        return entities
    }
}

@available(iOS 27.3, *)
extension PlaceEntityQuery: EnumerableEntityQuery {
    func allEntities() async throws -> [PlaceEntity] {
        try await suggestedEntities()
    }
}

@available(iOS 27.3, *)
extension PlaceEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.displayName = name
        return attributes
    }
}

#else
@available(iOS 17.0, *)
struct PlaceEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Place")

    static var defaultQuery = PlaceEntityQuery()

    var id: String
    var name: String
    var rating: Int

    init(id: String, name: String, rating: Int = 0) {
        self.id = id
        self.name = name
        self.rating = rating
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 17.0, *)
struct PlaceEntityQuery: EntityQuery {
    /// App Group UserDefaults key written from Dart via setCachedValue.
    static let cacheKey = "app_intents.entities.com.example.app.PlaceEntity"

    func entities(for identifiers: [String]) async throws -> [PlaceEntity] {
        if let cached = Self._readCachedEntities() {
            let filtered = cached.filter { identifiers.contains($0.id) }
            if !filtered.isEmpty {
                return filtered
            }
        }
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.PlaceEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let rating = dict["rating"] as? Int
            return PlaceEntity(id: id, name: name, rating: rating ?? 0)
        }
    }

    func suggestedEntities() async throws -> [PlaceEntity] {
        if let cached = Self._readCachedEntities(), !cached.isEmpty {
            return cached
        }
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.PlaceEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let rating = dict["rating"] as? Int
            return PlaceEntity(id: id, name: name, rating: rating ?? 0)
        }
    }

    /// Reads cached entities from App Group UserDefaults.
    /// Accepts either a JSON string payload or a pre-decoded array of maps.
    private static func _readCachedEntities() -> [PlaceEntity]? {
        guard let raw = AppIntentsPlugin.getCached(forKey: cacheKey) else {
            return nil
        }
        let dicts: [[String: Any]]
        if let array = raw as? [[String: Any]] {
            dicts = array
        } else if let jsonString = raw as? String,
                let data = jsonString.data(using: .utf8),
                let parsed = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            dicts = parsed
        } else {
            return nil
        }
        let entities: [PlaceEntity] = dicts.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let rating = dict["rating"] as? Int
            return PlaceEntity(id: id, name: name, rating: rating ?? 0)
        }
        return entities
    }
}

@available(iOS 17.0, *)
extension PlaceEntityQuery: EnumerableEntityQuery {
    func allEntities() async throws -> [PlaceEntity] {
        try await suggestedEntities()
    }
}

@available(iOS 26.0, *)
extension PlaceEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet()
        attributes.displayName = name
        return attributes
    }
}

#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
@available(iOS 27.3, *)
extension PlaceEntityQuery: IndexedEntityQuery {
    func reindexEntities(
        for identifiers: [String],
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await entities(for: identifiers)
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }

    func reindexAllEntities(
        indexDescription: CSSearchableIndexDescription
    ) async throws {
        let refreshed = try await suggestedEntities()
        try await CSSearchableIndex.default().indexAppEntities(refreshed)
    }
}
#endif
#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
@available(iOS 27.3, *)
struct GuideEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Guide")

    static var defaultQuery = GuideEntityQuery()

    var id: String
    var name: String
    @Property(title: "text", description: "The full text of the guide", indexingKey: \.contentDescription)
    var text: String?
    @Property(title: "Notes", authenticationPolicy: .requiresLocalDeviceAuthentication)
    var notes: String?

    init(id: String, name: String, text: String? = nil, notes: String? = nil) {
        self.id = id
        self.name = name
        self.text = text
        self.notes = notes
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 27.3, *)
struct GuideEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [GuideEntity] {
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.GuideEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let text = dict["text"] as? String
            let notes = dict["notes"] as? String
            return GuideEntity(id: id, name: name, text: text, notes: notes)
        }
    }

    func suggestedEntities() async throws -> [GuideEntity] {
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.GuideEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let text = dict["text"] as? String
            let notes = dict["notes"] as? String
            return GuideEntity(id: id, name: name, text: text, notes: notes)
        }
    }
}

#else
@available(iOS 18.4, *)
struct GuideEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation =
        TypeDisplayRepresentation(name: "Guide")

    static var defaultQuery = GuideEntityQuery()

    var id: String
    var name: String
    @Property(indexingKey: \.contentDescription)
    var text: String?
    var notes: String?

    init(id: String, name: String, text: String? = nil, notes: String? = nil) {
        self.id = id
        self.name = name
        self.text = text
        self.notes = notes
    }

    var displayRepresentation: DisplayRepresentation {
        return DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 18.4, *)
struct GuideEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [GuideEntity] {
        let results = try await FlutterBridge.shared.queryEntities(
            entityIdentifier: "com.example.app.GuideEntity",
            identifiers: identifiers
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let text = dict["text"] as? String
            let notes = dict["notes"] as? String
            return GuideEntity(id: id, name: name, text: text, notes: notes)
        }
    }

    func suggestedEntities() async throws -> [GuideEntity] {
        let results = try await FlutterBridge.shared.suggestedEntities(
            entityIdentifier: "com.example.app.GuideEntity"
        )
        return results.compactMap { dict in
            guard let id = dict["id"] as? String,
                let name = dict["name"] as? String else {
                return nil
            }
            let text = dict["text"] as? String
            let notes = dict["notes"] as? String
            return GuideEntity(id: id, name: name, text: text, notes: notes)
        }
    }
}

#endif

#if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
@available(iOS 17.0, *)
struct GuideEntitySnippetView: View {
    let snippetTitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "book")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(snippetTitle)
                        .font(.headline)
                }
            }
        }
        .padding()
    }
}

@available(iOS 27.3, *)
extension GuideEntity: SnippetRepresentableEntity {
    static var snippet: some EntitySnippetContent<GuideEntity> {
        CardSnippet(supportedFamilies: [.standard]) { entity, _ in
            GuideEntitySnippetView(
                snippetTitle: "\(entity.name)"
            )
        }
    }
}
#endif
/// Lets Siri resolve "this" to the entity Dart passes to `setOnscreenEntity`.
/// Call it once at startup, from AppDelegate.
@available(iOS 17.0, *)
func registerOnscreenEntities() {
    AppIntentsPlugin.onscreenEntityResolver = { entityIdentifier, id in
        switch entityIdentifier {
        case "com.example.app.ProductEntity":
            return EntityIdentifier(for: ProductEntity.self, identifier: id)
        case "com.example.app.BoardEntity":
            #if APP_INTENTS_WWDC26
            guard #available(iOS 27.0, *) else { return nil }
            return EntityIdentifier(for: BoardEntity.self, identifier: id)
            #else
            guard #available(iOS 18.4, *) else { return nil }
            return EntityIdentifier(for: BoardEntity.self, identifier: id)
            #endif
        case "com.example.app.StoreEntity":
            return EntityIdentifier(for: StoreEntity.self, identifier: id)
        case "com.example.app.DeviceEntity":
            #if APP_INTENTS_WWDC26
            return nil
            #else
            return EntityIdentifier(for: DeviceEntity.self, identifier: id)
            #endif
        case "com.example.app.TeamEntity":
            return EntityIdentifier(for: TeamEntity.self, identifier: id)
        case "com.example.app.MovieEntity":
            return EntityIdentifier(for: MovieEntity.self, identifier: id)
        case "com.example.app.ShowEntity":
            #if APP_INTENTS_WWDC26
            return nil
            #else
            return EntityIdentifier(for: ShowEntity.self, identifier: id)
            #endif
        case "com.example.app.PlaceEntity":
            #if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
            guard #available(iOS 27.3, *) else { return nil }
            return EntityIdentifier(for: PlaceEntity.self, identifier: id)
            #else
            return EntityIdentifier(for: PlaceEntity.self, identifier: id)
            #endif
        case "com.example.app.GuideEntity":
            #if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
            guard #available(iOS 27.3, *) else { return nil }
            return EntityIdentifier(for: GuideEntity.self, identifier: id)
            #else
            guard #available(iOS 18.4, *) else { return nil }
            return EntityIdentifier(for: GuideEntity.self, identifier: id)
            #endif
        default:
            return nil
        }
    }
}

/// `AppShortcutsBuilder` accepts `if #available` only from iOS 17.4.
@available(iOS 17.0, *)
@resultBuilder
enum AvailabilityShortcutsBuilder {
    static func buildExpression(_ shortcut: AppShortcut) -> [AppShortcut] {
        [shortcut]
    }

    static func buildBlock(_ shortcuts: [AppShortcut]...) -> [AppShortcut] {
        shortcuts.flatMap { $0 }
    }

    static func buildLimitedAvailability(_ shortcuts: [AppShortcut]) -> [AppShortcut] {
        shortcuts
    }

    static func buildOptional(_ shortcuts: [AppShortcut]?) -> [AppShortcut] {
        shortcuts ?? []
    }
}

@available(iOS 17.0, *)
struct AppShortcuts: AppShortcutsProvider {
    @AvailabilityShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AnnounceTaskIntent(),
            phrases: [
                "Announce a task in \(.applicationName)"
            ],
            shortTitle: "Announce Task",
            systemImageName: "megaphone"
        )
        #if APP_INTENTS_WWDC26 && canImport(AppIntents, _version: 301.2)
        if #available(iOS 27.3, *) {
            AppShortcut(
                intent: VisitPlaceIntent(),
                phrases: [
                    "Visit \(\.$place) in \(.applicationName)"
                ],
                shortTitle: "Visit Place",
                systemImageName: "mappin"
            )
        }
        #else
        AppShortcut(
            intent: VisitPlaceIntent(),
            phrases: [
                "Visit \(\.$place) in \(.applicationName)"
            ],
            shortTitle: "Visit Place",
            systemImageName: "mappin"
        )
        #endif
        #if APP_INTENTS_WWDC26
        if #available(iOS 27.0, *) {
            AppShortcut(
                intent: ShowBoardIntent(),
                phrases: [
                    "Show a board in \(.applicationName)"
                ],
                shortTitle: "Show Board",
                systemImageName: "rectangle"
            )
        }
        #else
        if #available(iOS 18.4, *) {
            AppShortcut(
                intent: ShowBoardIntent(),
                phrases: [
                    "Show a board in \(.applicationName)"
                ],
                shortTitle: "Show Board",
                systemImageName: "rectangle"
            )
        }
        #endif
    }
}

@available(iOS 17.0, *)
extension AppShortcuts {
    /// Lets Dart refresh App Shortcut parameters, and refreshes them now.
    ///
    /// A phrase with an entity parameter stays hidden until the system has
    /// fetched the entities once. Call this from AppDelegate after
    /// `AppIntentsPlugin.configure(appGroupIdentifier:)` and the FlutterBridge
    /// executors, so a fetch the cache cannot answer reaches Dart.
    static func registerParameterUpdater() {
        AppIntentsPlugin.registerShortcutParameterUpdater(
            entityCacheKeys: [
                "app_intents.entities.com.example.app.BoardEntity",
                "app_intents.entities.com.example.app.TeamEntity",
                "app_intents.entities.com.example.app.ShowEntity",
                "app_intents.entities.com.example.app.PlaceEntity",
            ]
        ) {
            AppShortcuts.updateAppShortcutParameters()
        }
    }
}

