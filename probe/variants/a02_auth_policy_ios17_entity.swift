import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

struct Bank: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Bank"
    @available(iOS 27.3, *)
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }
    static var defaultQuery = BankQuery()
    var id: String
    @Property(title: "Name") var name: String
    init(id: String) { self.id = id; self.name = "" }
    var displayRepresentation: DisplayRepresentation { "Bank" }
}
struct BankQuery: EntityQuery { func entities(for identifiers: [String]) async throws -> [Bank] { [] } }
