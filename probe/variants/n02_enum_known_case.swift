import AppIntents
import AppIntentsBridge
import app_intents
import SwiftUI
import UIKit

@available(iOS 27.0, *)
@AppEnum(schema: .whiteboard.color)
enum ColorE: String, AppEnum {
    case red, blue
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "ColorE"
    static var caseDisplayRepresentations: [ColorE: DisplayRepresentation] = [.red: "red", .blue: "blue"]
}