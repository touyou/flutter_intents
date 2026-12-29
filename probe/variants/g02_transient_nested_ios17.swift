import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

struct Stop17: TransientAppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Stop"
    @Property(title: "City") var city: String
    @Property(title: "Tags") var tags: [String]
    init() {}
    var displayRepresentation: DisplayRepresentation { "Stop" }
}
struct Trip17: TransientAppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Trip"
    @Property(title: "Start") var start: Stop17
    @Property(title: "Stops") var stops: [Stop17]
    @Property(title: "Days") var days: [Date]?
    init() {}
    var displayRepresentation: DisplayRepresentation { "Trip" }
}

@available(iOS 17.0, *)

struct Plan17: AppIntent {
    static var title: LocalizedStringResource = "Plan17"
    static var description = IntentDescription("Does Plan17")
    @Parameter(title: "trip")
    var trip: Trip17
    func perform() async throws -> some IntentResult { return .result() }
}

