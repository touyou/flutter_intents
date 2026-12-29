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

AVC='APP_INTENTS_WWDC26'
def strq(n): return f'''@available(iOS 27.0, *)
extension {n}Query: EntityStringQuery {{ func entities(matching string: String) async throws -> [{n}] {{ [] }} }}'''
def ent2(name,schema,props,own=()):
    body='\n'.join(own)
    ini=', '.join(f'{n}: {t}' for n,t in props)
    return f'''@available(iOS 27.0, *)
@AppEntity(schema: .{schema})
struct {name}: AppEntity {{
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "{name}"
    static var defaultQuery = {name}Query()
    var id: String
{body}
{chr(10).join(f"    var {n}: {t}" for n,t in props)}
    init(id: String, {ini}) {{ self.id = id; {'; '.join(f'self.{n} = {n}' for n,_ in props)} }}
    var displayRepresentation: DisplayRepresentation {{ "{name}" }}
}}
@available(iOS 27.0, *)
struct {name}Query: EntityQuery {{ func entities(for identifiers: [String]) async throws -> [{name}] {{ [] }} }}
'''
P=[('name','String'),('isFavorite','Bool')]
w('e10_extra_plain',ent2('PersonE','photos.recognizedPerson',P,['    var nickname: String = ""']))
w('e11_extra_property',ent2('PersonE','photos.recognizedPerson',P,['    @Property(title: "Nickname") var nickname: String?']))
w('e12_extra_property_required',ent2('PersonE','photos.recognizedPerson',P,['    @Property(title: "Count") var count: Int']).replace('self.id = id;','self.id = id; self.count = 0;'))
B=[('title','String'),('creationDate','Date'),('lastModificationDate','Date')]
b0=ent('BoardE','whiteboard.board',B); b=b0+strq('BoardE')
op=lambda **k:intent('OpenB','whiteboard.openBoard',[('target','BoardE')]+k.pop('x',[]),**k)
upd=intent('UpdB','whiteboard.updateBoard',[('target','BoardE'),('title','String?')])
w('i10_string_query',b,op(),upd)
w('i11_indexed',b0,'@available(iOS 27.0, *)\nextension BoardE: IndexedEntity {}',op(),upd)
w('i12_value_query',b0,'''@available(iOS 27.0, *)
struct BoardEValueQuery: IntentValueQuery { func values(for input: String) async throws -> [BoardE] { [] } }''',op(),upd)
w('i13_enumerable',b0,'''@available(iOS 27.0, *)
extension BoardEQuery: EnumerableEntityQuery { func allEntities() async throws -> [BoardE] { [] } }''',op(),upd)
w('i14_extra_optional',b,op(x=[('note','String?')]))
w('i15_extra_required_upd',b,intent('UpdB','whiteboard.updateBoard',[('target','BoardE'),('title','String?'),('note','String')]))
w('i16_dialog_value',b,op(ret='some IntentResult & ReturnsValue<String> & ProvidesDialog',body='.result(value: "x", dialog: "ok")'))
w('i17_param_required_as_optional',b,intent('UpdB','whiteboard.updateBoard',[('target','BoardE?'),('title','String?')]))
w('i18_param_optional_as_required',b,intent('UpdB','whiteboard.updateBoard',[('target','BoardE'),('title','String')]))
w('i19_delete',b,intent('DelB','whiteboard.deleteBoard',[('entities','[BoardE]')]))
w('i20_search','@available(iOS 27.0, *)\n@AppIntent(schema: .system.searchInApp)\nstruct S: AppIntent {\n    static var title: LocalizedStringResource = "S"\n    static var searchScopes: [StringSearchScope] = [.general]\n    @Parameter(title: "criteria") var criteria: StringSearchCriteria\n    func perform() async throws -> some IntentResult { .result() }\n}')
w('i21_audio_start',intent('J','journal.createAudioEntry',[]))
w('i22_no_return_needed',b,intent('CreateB','whiteboard.createBoard',[('title','String?')]))
w('i23_return_ok',b,intent('CreateB','whiteboard.createBoard',[('title','String?')],ret='some IntentResult & ReturnsValue<BoardE>',body='.result(value: BoardE(id: "", title: "", creationDate: .now, lastModificationDate: .now))'))
en=lambda cs:f'''@available(iOS 27.0, *)
@AppEnum(schema: .whiteboard.color)
enum ColorE: String, AppEnum {{
    case {cs}
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "ColorE"
    static var caseDisplayRepresentations: [ColorE: DisplayRepresentation] = [{', '.join(f'.{c.strip()}: "{c.strip()}"' for c in cs.split(','))}]
}}'''
w('n01_enum_custom_cases',en('foo, bar'))
w('n02_enum_known_case',en('red, blue'))
ext='@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)\nextension OpenB: ToolIntent {}'
w('t01_tool_shortcuts_domain_ext',b,op(after=ext))
w('t02_tool_shortcuts_domain_macro',b,op(avail='iOS 27.3',macro='@AppIntent(.tool, schema: .whiteboard.openBoard)').replace('extension','extension'))
w('t05_tool_ext_update',b,upd,'@available(iOS 27.3, macOS 27.3, visionOS 27.3, *)\nextension UpdB: ToolIntent {}')
w('a03_policy_on_schema',ent2('PersonE','photos.recognizedPerson',P,['    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }']).replace('27.0','27.3'))
w('o01_onscreen',ent('Plain17',None,[('name','String')],avail='iOS 17.0'),'''@MainActor
enum Onscreen {
    static func bind(_ activity: NSUserActivity, id: String) {
        if #available(iOS 18.2, *) { activity.appEntityIdentifier = EntityIdentifier(for: Plain17.self, identifier: id) }
    }
    static func elements(_ view: UIView) {
        if #available(iOS 18.4, *) {
            view.appEntityUIElementProvider = { view, context in
                [AppEntityUIElement(identifier: EntityIdentifier(for: Plain17.self, identifier: "x"), bounds: .zero, state: .init(isSelected: true))]
            }
            view.appEntityIdentifier = EntityIdentifier(for: Plain17.self, identifier: "x")
        }
    }
}''')
import shutil
for g in pathlib.Path('gen').glob('*.swift'): shutil.copy(g,V/g.name)
w('i30_entity_collection',b,intent('DelB','whiteboard.deleteBoard',[('entities','EntityCollection<BoardE>')]))
