import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.3, *)
@AppEntity(.generable)
struct Stop: TransientAppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Stop"
    @Property(title: "City", description: "City name") var city: String
    @Property(title: "Tags", description: "Tags") var tags: [String]
    init() {}
    var displayRepresentation: DisplayRepresentation { "Stop" }
}
@available(iOS 27.3, *)
@AppEntity(.generable)
struct Trip: TransientAppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Trip"
    @Property(title: "Start", description: "First stop") var start: Stop
    @Property(title: "End", description: "Last stop") var end: Stop?
    @Property(title: "Stops", description: "All stops") var stops: [Stop]
    @Property(title: "Days", description: "Days") var days: [Date]?
    @Property(title: "Kinds", description: "Kinds") var kinds: [Kind]
    init() {}
    var displayRepresentation: DisplayRepresentation { "Trip" }
}
@available(iOS 17.0, *)
enum Kind: String, AppEnum {
    case a, b
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Kind"
    static var caseDisplayRepresentations: [Kind: DisplayRepresentation] = [.a: "A", .b: "B"]
}

@available(iOS 27.3, *)
@AppIntent(.tool)
struct Plan: AppIntent {
    static var title: LocalizedStringResource = "Plan"
    static var description = IntentDescription("Does Plan")
    @Parameter(title: "trip")
    var trip: Trip
    @Parameter(title: "extra")
    var extra: [Trip]?
    func perform() async throws -> some IntentResult { return .result() }
}

