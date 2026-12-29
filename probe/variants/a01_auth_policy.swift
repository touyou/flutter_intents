import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.3, *)
struct Bank: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Bank"
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }
    static var defaultQuery = BankQuery()
    var id: String
    @Property(title: "Balance", description: "Balance", authenticationPolicy: .requiresLocalDeviceAuthentication) var balance: Double
    @Property(title: "Name", authenticationPolicy: .requiresAuthentication) var name: String
    init(id: String) { self.id = id; self.balance = 0; self.name = "" }
    var displayRepresentation: DisplayRepresentation { "Bank" }
}
@available(iOS 27.3, *)
struct BankQuery: EntityQuery { func entities(for identifiers: [String]) async throws -> [Bank] { [] } }
