import pathlib
V=pathlib.Path('variants'); V.mkdir(exist_ok=True)
def ent(name,schema,props,extra='',avail='iOS 27.0',conf=''):
    m=f'@AppEntity(schema: .{schema})\n' if schema else ''
    ini=', '.join(f'{n}: {t}' for n,t in props)
    return f'''@available({avail}, *)
{m}struct {name}: AppEntity {{
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "{name}"
    static var defaultQuery = {name}Query()
    var id: String
{chr(10).join(f"    var {n}: {t}" for n,t in props)}
{extra}
    init(id: String, {ini}) {{ self.id = id; {'; '.join(f'self.{n} = {n}' for n,_ in props)} }}
    var displayRepresentation: DisplayRepresentation {{ "{name}" }}
}}
@available({avail}, *)
struct {name}Query: EntityQuery {{
    func entities(for identifiers: [String]) async throws -> [{name}] {{ [] }}
    func suggestedEntities() async throws -> [{name}] {{ [] }}
}}
'''
def intent(name,schema,params,ret='some IntentResult',body='.result()',avail='iOS 27.0',macro=None,after=''):
    m=macro or (f'@AppIntent(schema: .{schema})' if schema else '')
    ps='\n'.join(f'    @Parameter(title: "{n}")\n    var {n}: {t}' for n,t in params)
    return f'''@available({avail}, *)
{m}
struct {name}: AppIntent {{
    static var title: LocalizedStringResource = "{name}"
    static var description = IntentDescription("Does {name}")
{ps}
    func perform() async throws -> {ret} {{ return {body} }}
}}
{after}
'''
H='import AppIntents\nimport AppIntentsBridge\nimport app_intents\nimport SwiftUI\nimport UIKit\n\n'
def w(n,*parts): (V/f'{n}.swift').write_text(H+'\n'.join(parts))
person=[('name','String'),('isFavorite','Bool')]
w('e01_all_required',ent('PersonE','photos.recognizedPerson',person))
w('e02_missing_required',ent('PersonE','photos.recognizedPerson',person[:1]))
w('e03_extra_property',ent('PersonE','photos.recognizedPerson',person+[('nickname','String')]))
w('e04_required_as_optional',ent('PersonE','photos.recognizedPerson',[('name','String?'),('isFavorite','Bool')]))
w('e05_wrong_type',ent('PersonE','photos.recognizedPerson',[('name','String'),('isFavorite','String')]))
asset=[('isFavorite','Bool'),('isHidden','Bool'),('hasSuggestedEdits','Bool')]
w('e06_missing_optional',ent('AssetE','photos.asset',asset))
w('e07_missing_all_optional',ent('BookE','books.book',[('note','String')]))
w('e08_optional_as_required',ent('BookE','books.book',[('title','String'),('seriesTitle','String?'),('author','String?'),('genre','String?'),('purchaseDate','Date?'),('url','URL?')]))
board=ent('BoardE','whiteboard.board',[('title','String'),('creationDate','Date'),('lastModificationDate','Date')])
w('i01_ok',board,intent('OpenB','whiteboard.openBoard',[('target','BoardE')]),intent('UpdB','whiteboard.updateBoard',[('target','BoardE'),('title','String?')]))
w('i02_missing_required',board,intent('OpenB','whiteboard.openBoard',[]))
w('i03_missing_optional',board,intent('UpdB','whiteboard.updateBoard',[('target','BoardE')]))
w('i04_extra_required',board,intent('OpenB','whiteboard.openBoard',[('target','BoardE'),('note','String')]))
w('i05_extra_optional',board,intent('OpenB','whiteboard.openBoard',[('target','BoardE'),('note','String?')]))
w('i06_missing_return',intent('CreateAlarm','journal.createEntry',[]))
w('i07_plain_entity_for_schema_entity',ent('PlainE',None,[('name','String')]),intent('OpenB','whiteboard.openBoard',[('target','PlainE')]))
w('i08_dialog_result',board,intent('OpenB','whiteboard.openBoard',[('target','BoardE')],ret='some IntentResult & ProvidesDialog',body='.result(dialog: "ok")'))
w('i09_system_open',ent('PlainE',None,[('name','String')]),intent('OpenP','system.open',[('target','PlainE')]))
# tool + schema
w('t01_tool_shortcuts_domain_ext',board,intent('OpenB','whiteboard.openBoard',[('target','BoardE')],after='@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)\nextension OpenB: ToolIntent {}'))
w('t02_tool_shortcuts_domain_macro',board,intent('OpenB',None,[('target','BoardE')],avail='iOS 27.3',macro='@AppIntent(.tool, schema: .whiteboard.openBoard)'))
w('t03_tool_primary_domain_ext',intent('MkStation','audio.createStation',[],after='@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)\nextension MkStation: ToolIntent {}'))
w('t04_tool_plain_ext',intent('Plain',None,[('text','String')],avail='iOS 17.0',after='@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)\nextension Plain: ToolIntent {}'))
# generable
gen='''@available(iOS 27.3, *)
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
'''
w('g01_generable_nested',gen,intent('Plan',None,[('trip','Trip'),('extra','[Trip]?')],avail='iOS 27.3',macro='@AppIntent(.tool)'))
w('g02_transient_nested_ios17','''struct Stop17: TransientAppEntity {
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
''',intent('Plan17',None,[('trip','Trip17')],avail='iOS 17.0'))
# auth policy
w('a01_auth_policy','''@available(iOS 27.3, *)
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
''')
w('a02_auth_policy_ios17_entity','''struct Bank: AppEntity {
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
''')
plain17=ent('Plain17',None,[('name','String')],avail='iOS 17.0')
w('s01_card_snippet',plain17,'''@available(iOS 27.3, *)
extension Plain17: SnippetRepresentableEntity {
    static var snippet: some EntitySnippetContent<Plain17> {
        CardSnippet(supportedFamilies: [.standard, .compact]) { entity, _ in
            Text("\\(entity.name)")
        }
    }
}
''')
w('o01_onscreen',plain17,'''@MainActor
enum Onscreen {
    static func bind(_ activity: NSUserActivity, id: String) {
        if #available(iOS 18.2, *) {
            activity.appEntityIdentifier = EntityIdentifier(for: Plain17.self, identifier: id)
        }
    }
    static func elements(_ view: UIView) {
        if #available(iOS 18.4, *) {
            view.appEntityUIElementProvider = { view, context in
                [AppEntityUIElement(identifier: EntityIdentifier(for: Plain17.self, identifier: "x"), bounds: .zero, state: .init(isSelected: true))]
            }
        }
        if #available(iOS 18.2, *) {
            view.appEntityIdentifier = EntityIdentifier(for: Plain17.self, identifier: "x")
        }
    }
}
''')
