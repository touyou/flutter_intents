// Verification helper: emits a Swift file exercising the WWDC26 experimental
// features so it can be `swiftc -typecheck`ed against the beta iOS 27 SDK —
// the load-bearing check (golden tests only assert the emitted strings, not
// that they compile). Driven by `scripts/verify_experimental_swift.sh`.
//
// Usage: dart run tool/emit_experimental_swift.dart <out.swift> [--exportable]
//
// `--exportable` drops the schemas this package cannot satisfy yet, so an app
// target that compiles the output also gets through the metadata export.
//
// Avoids cache-key features (enumerable/indexed/persistedCacheKey) so the
// output references only AppIntents + AppIntentsBridge (FlutterBridge), not the
// Flutter plugin module, keeping the typecheck self-contained.
import 'dart:io';

import 'package:app_intents_codegen/src/experimental/experimental_features.dart';
import 'package:app_intents_codegen/src/generator/swift_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/enum_info.dart';
import 'package:app_intents_codegen/src/models/generable_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:app_intents_codegen/src/models/snippet_info.dart';
import 'package:app_intents_codegen/src/models/union_info.dart';
import 'package:app_intents_codegen/src/schema/app_schema_check.dart';

void main(List<String> args) {
  final exportable = args.contains('--exportable');
  final out =
      args.where((a) => !a.startsWith('--')).firstOrNull ??
      'GeneratedVerify.swift';

  const gen = SwiftGenerator(
    experimental: ExperimentalFeatures(masterEnabled: true),
  );

  // Entity exercising the four new entity-level features (#51/#54/#55) with no
  // cache-key features, so it stays iOS 17 base + additive #if blocks.
  const productEntity = EntityInfo(
    className: 'ProductEntity',
    identifier: 'com.example.app.ProductEntity',
    title: 'Product',
    pluralTitle: 'Products',
    valueQuery: true, // #51
    exportAs: EntityExportKind.person, // #54
    importable: true, // #129 — exporting: + importing: in one representation
    syncable: true, // #55 SyncableEntity
    relevantEntities: true, // #55 RelevantEntities donator
    // #202: an entity card, on an entity that stays at iOS 17.
    snippet: SnippetInfo(
      title: '{name}',
      rows: [
        SnippetRowInfo(label: 'Detail', value: '{detail}'),
        SnippetRowInfo(label: 'Price', value: '{price}'),
        SnippetRowInfo(label: 'Stock', value: '{stock}'),
        SnippetRowInfo(label: 'Restock', value: '{restock}'),
      ],
    ),
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
      EntityPropertyInfo(
        fieldName: 'detail',
        dartType: 'String',
        role: EntityPropertyRole.subtitle,
      ),
      EntityPropertyInfo(
        fieldName: 'price',
        dartType: 'double',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Price',
      ),
      EntityPropertyInfo(
        fieldName: 'stock',
        dartType: 'int?',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Stock',
      ),
      EntityPropertyInfo(
        fieldName: 'restock',
        dartType: 'DateTime?',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Restock',
      ),
    ],
  );

  // Entity exercising already-merged #49 schema + #55 ownership
  // (regression guard), again without cache-key features.
  const boardEntity = EntityInfo(
    className: 'BoardEntity',
    identifier: 'com.example.app.BoardEntity',
    title: 'Board',
    pluralTitle: 'Boards',
    schema: 'whiteboard.board', // #49
    ownership: EntityOwnershipType.shared, // #55 ownership
    // #133: IndexedEntity + IndexedEntityQuery re-indexing.
    indexed: true,
    // #51 on a schema entity: the query must follow the entity into BOTH
    // branches (iOS 27 in the #if, iOS 26 in the #else) or it would reference
    // a type newer than itself.
    valueQuery: true,
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'title',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
      EntityPropertyInfo(
        fieldName: 'creationDate',
        dartType: 'DateTime',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Created',
      ),
      EntityPropertyInfo(
        fieldName: 'lastModificationDate',
        dartType: 'DateTime',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Modified',
      ),
      EntityPropertyInfo(
        fieldName: 'body',
        dartType: 'String?',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Body',
        indexingKey: 'contentDescription', // #50
      ),
    ],
  );

  // Entities exercising the extended export catalog (#128): a place built from
  // coordinate + address export fields, and a currency amount. Both throw from
  // the export closure, which is what forces the AppIntentsBridge import.
  const storeEntity = EntityInfo(
    className: 'StoreEntity',
    identifier: 'com.example.app.StoreEntity',
    title: 'Store',
    pluralTitle: 'Stores',
    exportAs: EntityExportKind.place, // #128
    importable: true, // #129
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
      // Optional coordinate halves and a non-optional address, so the emitted
      // optional-normalizing locals are exercised in both shapes.
      EntityPropertyInfo(
        fieldName: 'latitude',
        dartType: 'double?',
        role: EntityPropertyRole.none,
        exportRole: EntityExportRoleKind.latitude,
      ),
      EntityPropertyInfo(
        fieldName: 'longitude',
        dartType: 'double?',
        role: EntityPropertyRole.none,
        exportRole: EntityExportRoleKind.longitude,
      ),
      EntityPropertyInfo(
        fieldName: 'address',
        dartType: 'String',
        role: EntityPropertyRole.none,
        exportRole: EntityExportRoleKind.address,
      ),
    ],
  );

  // Entity exercising the dual identifier (#132): a local id paired with a
  // server-assigned stable one. The whole entity + query dual-branches, since
  // SyncableEntityIdentifier is iOS 27 only.
  const deviceEntity = EntityInfo(
    className: 'DeviceEntity',
    identifier: 'com.example.app.DeviceEntity',
    title: 'Device',
    pluralTitle: 'Devices',
    syncable: true,
    relevantEntities: true,
    properties: [
      EntityPropertyInfo(
        fieldName: 'localId',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
      EntityPropertyInfo(
        fieldName: 'serverId',
        dartType: 'String',
        role: EntityPropertyRole.none,
        isStableId: true,
      ),
    ],
  );

  // Union returning several entity types from one IntentValueQuery (#133).
  const searchResult = UnionInfo(
    className: 'SearchResult',
    identifier: 'com.example.app.SearchResult',
    valueQuery: true,
    cases: [
      UnionCaseInfo(
        dartClassName: 'ProductResult',
        entityType: 'ProductEntity',
      ),
      UnionCaseInfo(dartClassName: 'BoardResult', entityType: 'BoardEntity'),
    ],
  );

  // Intent exercising #52 execution control + #49 schema.
  const renameBoardIntent = IntentInfo(
    className: 'RenameBoardIntent',
    identifier: 'com.example.app.renameBoard',
    title: 'Rename Board',
    description: 'Renames a board',
    implementation: IntentImplementationType.dart,
    schema: 'whiteboard.updateBoard', // #49
    longRunning: true, // #52
    cancellable: true, // #52
    // iOS 16 API emitted in both branches of a dual-branch intent.
    authenticationPolicy:
        IntentAuthenticationType.requiresLocalDeviceAuthentication,
    // A `{result.…}` template on a long-running intent: the invoke runs inside
    // the wrapper closure, so the payload must be bound outside it or the
    // interpolation locals are out of scope at the return statement.
    resultDialogTemplate: 'Renamed to {result.title}',
    snippet: SnippetInfo(
      title: '{result.title}',
      rows: [SnippetRowInfo(label: 'Status', value: '{result.status}')],
    ),
    parameters: [
      IntentParamInfo(
        fieldName: 'target',
        dartType: 'String',
        title: 'Board',
        isOptional: false,
        entityType: 'BoardEntity',
      ),
      IntentParamInfo(
        fieldName: 'title',
        dartType: 'String?',
        title: 'Title',
        isOptional: true,
      ),
      // #131: an optional parameter the handler can ask the system to prompt
      // for mid-run. iOS 16 API, so it must compile in BOTH branches.
      IntentParamInfo(
        fieldName: 'note',
        dartType: 'String?',
        title: 'Note',
        isOptional: true,
        requestValue: true,
      ),
      IntentParamInfo(
        fieldName: 'due',
        dartType: 'DateTime?',
        title: 'Due',
        isOptional: true,
        requestValue: true,
      ),
    ],
  );

  // `DeleteIntent` through a schema, whose entity list has to be an array.
  const deleteBoardsIntent = IntentInfo(
    className: 'DeleteBoardsIntent',
    identifier: 'com.example.app.deleteBoards',
    title: 'Delete Boards',
    implementation: IntentImplementationType.dart,
    schema: 'whiteboard.deleteBoard',
    parameters: [
      IntentParamInfo(
        fieldName: 'entities',
        dartType: 'List<String>',
        title: 'Boards',
        isOptional: false,
        entityCollectionType: 'BoardEntity',
      ),
    ],
  );

  // A plain intent, and its App Shortcut below, as new as the entity it takes:
  // iOS 27.0 with the schema, 18.4 for the indexingKey without.
  const showBoardIntent = IntentInfo(
    className: 'ShowBoardIntent',
    identifier: 'com.example.app.showBoard',
    title: 'Show Board',
    implementation: IntentImplementationType.dart,
    supportedModes: IntentModeType.foreground,
    parameters: [
      IntentParamInfo(
        fieldName: 'board',
        dartType: 'String',
        title: 'Board',
        isOptional: false,
        entityType: 'BoardEntity',
      ),
    ],
  );

  // Intent exercising the dual-text + symbol result dialog (ADR 0006). Not
  // experimental — `IntentDialog(full:supporting:)` is iOS 16 and the symbol
  // form is iOS 17.2, reached through an `if #available` — but it still has to
  // compile, and only a typecheck proves the availability dance is right.
  const dialogIntent = IntentInfo(
    className: 'AnnounceTaskIntent',
    identifier: 'com.example.app.announceTask',
    title: 'Announce Task',
    implementation: IntentImplementationType.dart,
    resultDialogTemplate: 'I created the task {title}',
    resultDialogSupportingTemplate: 'Task created',
    resultDialogSystemImageName: 'checkmark.circle',
    // Plain-iOS-17 struct carrying an authenticationPolicy.
    authenticationPolicy: IntentAuthenticationType.alwaysAllowed,
    // ADR 0007: the declarative snippet card, reading both an intent parameter
    // and a key of the Dart handler's result.
    snippet: SnippetInfo(
      title: '{title}',
      subtitle: 'Saved to {result.listName}',
      systemImageName: 'checkmark.circle.fill',
      rows: [
        SnippetRowInfo(label: 'Due', value: '{result.dueDate}'),
        SnippetRowInfo(label: 'List', value: 'Inbox'),
      ],
    ),
    parameters: [
      IntentParamInfo(
        fieldName: 'title',
        dartType: 'String',
        title: 'Title',
        isOptional: false,
      ),
    ],
  );

  // A Swift-implemented intent: perform() calls the host's native handler.
  const nativeIntent = IntentInfo(
    className: 'QuickActionIntent',
    identifier: 'com.example.app.quickAction',
    title: 'Quick Action',
    implementation: IntentImplementationType.swift,
    supportedModes: IntentModeType.foreground,
    parameters: [],
  );

  // #151: a capped suggestion list. Enumerable + indexed, so allEntities()
  // and reindexAllEntities() both have to reach the uncapped
  // completeEntities() helper rather than suggestedEntities().
  const teamEntity = EntityInfo(
    className: 'TeamEntity',
    identifier: 'com.example.app.TeamEntity',
    title: 'Team',
    pluralTitle: 'Teams',
    enumerable: true,
    indexed: true,
    suggestedLimit: 10,
    displaySystemImageName: 'person.2',
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
    ],
  );

  // 27.3 SDK: a video-domain schema entity and an intent that takes it. Both
  // sit behind `canImport(AppIntents, _version: 301.2)` on top of the WWDC26
  // flag, so a 27.0–27.2 SDK compiles the stable form instead.
  final movieEntity = EntityInfo(
    className: 'MovieEntity',
    identifier: 'com.example.app.MovieEntity',
    title: 'Movie',
    pluralTitle: 'Movies',
    schema: exportable ? null : 'video.movie',
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
    ],
  );

  // A dual-id video entity with additive blocks: each names the 27.3-only
  // entity shape, so each has to sit behind the same gate as the entity.
  final showEntity = EntityInfo(
    className: 'ShowEntity',
    identifier: 'com.example.app.ShowEntity',
    title: 'Show',
    pluralTitle: 'Shows',
    schema: exportable ? null : 'video.tvShow',
    syncable: true,
    relevantEntities: true,
    indexed: true,
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
      EntityPropertyInfo(
        fieldName: 'serverId',
        dartType: 'String',
        role: EntityPropertyRole.none,
        isStableId: true,
      ),
    ],
  );

  // A donatable video-schema intent: its donator builds the 27.3 struct.
  final watchListIntent = IntentInfo(
    className: 'AddToWatchListIntent',
    identifier: 'com.example.app.addToWatchList',
    title: 'Add to Watch List',
    implementation: IntentImplementationType.dart,
    schema: exportable ? null : 'video.addToWatchList',
    donatable: true,
    parameters: [],
  );

  final playIntent = IntentInfo(
    className: 'PlayMovieIntent',
    identifier: 'com.example.app.playMovie',
    title: 'Play Movie',
    implementation: IntentImplementationType.dart,
    schema: exportable ? null : 'video.playContent',
    parameters: [
      IntentParamInfo(
        fieldName: 'movie',
        dartType: 'String',
        title: 'Movie',
        isOptional: false,
        entityType: 'MovieEntity',
      ),
    ],
  );

  // 27.3 SDK: a tool intent (ToolIntent conformance in its own gated extension).
  const lookupIntent = IntentInfo(
    className: 'LookUpTaskIntent',
    identifier: 'com.example.app.lookUpTask',
    title: 'Look Up Task',
    description: 'Finds a task by its title',
    // iOS 16 API, so it must compile in the stable branch too.
    searchKeywords: ['todo', 'reminder'],
    implementation: IntentImplementationType.dart,
    tool: true,
    parameters: [
      IntentParamInfo(
        fieldName: 'title',
        dartType: 'String',
        title: 'Title',
        isOptional: false,
      ),
    ],
  );

  // 27.3 SDK: property descriptions move the entity to iOS 27.3, and the
  // intent that takes it and that intent's App Shortcut follow.
  const placeEntity = EntityInfo(
    className: 'PlaceEntity',
    identifier: 'com.example.app.PlaceEntity',
    title: 'Place',
    pluralTitle: 'Places',
    authenticationPolicy: IntentAuthenticationType.requiresAuthentication,
    enumerable: true,
    indexed: true,
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
        exposeAsProperty: true,
        propertyTitle: 'Name',
        propertyDescription: 'What the person calls the place',
      ),
      EntityPropertyInfo(
        fieldName: 'rating',
        dartType: 'int',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Rating',
        propertyDescription: 'Stars from 1 to 5',
      ),
    ],
  );
  // Description and indexingKey together use a different initializer.
  const guideEntity = EntityInfo(
    className: 'GuideEntity',
    identifier: 'com.example.app.GuideEntity',
    title: 'Guide',
    pluralTitle: 'Guides',
    // #202: an entity card, on an entity that itself moves to 27.3.
    snippet: SnippetInfo(title: '{name}', systemImageName: 'book'),
    properties: [
      EntityPropertyInfo(
        fieldName: 'id',
        dartType: 'String',
        role: EntityPropertyRole.id,
      ),
      EntityPropertyInfo(
        fieldName: 'name',
        dartType: 'String',
        role: EntityPropertyRole.title,
      ),
      EntityPropertyInfo(
        fieldName: 'text',
        dartType: 'String?',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyDescription: 'The full text of the guide',
        indexingKey: 'contentDescription',
      ),
      EntityPropertyInfo(
        fieldName: 'notes',
        dartType: 'String?',
        role: EntityPropertyRole.none,
        exposeAsProperty: true,
        propertyTitle: 'Notes',
        authenticationPolicy:
            IntentAuthenticationType.requiresLocalDeviceAuthentication,
      ),
    ],
  );
  const visitIntent = IntentInfo(
    className: 'VisitPlaceIntent',
    identifier: 'com.example.app.visitPlace',
    title: 'Visit Place',
    description: 'Marks a place as visited',
    implementation: IntentImplementationType.dart,
    tool: true,
    parameters: [
      IntentParamInfo(
        fieldName: 'place',
        dartType: 'String',
        title: 'Place',
        description: 'The place the person visited',
        isOptional: false,
        entityType: 'PlaceEntity',
      ),
    ],
  );

  // 27.3 SDK: a generable entity as a tool parameter, with every property type
  // and both a required and an optional parameter.
  const placeSearch = GenerableInfo(
    className: 'PlaceSearch',
    title: 'Place Search',
    displayTemplate: '{text}, {minimumRating}',
    properties: [
      GenerablePropertyInfo(
        fieldName: 'text',
        dartType: 'String',
        title: 'Text',
        description: 'What the place is called or serves',
      ),
      GenerablePropertyInfo(
        fieldName: 'openNow',
        dartType: 'bool',
        title: 'Open Now',
        description: 'Whether the place has to be open now',
      ),
      GenerablePropertyInfo(
        fieldName: 'tab',
        dartType: 'TabEnum',
        title: 'Tab',
        description: 'Where to show the result',
        enumCases: ['home', 'team', 'other'],
      ),
      GenerablePropertyInfo(
        fieldName: 'minimumRating',
        dartType: 'int?',
        title: 'Minimum Rating',
        description: 'Fewest stars to accept, 1 to 5',
      ),
      GenerablePropertyInfo(
        fieldName: 'maximumDistance',
        dartType: 'double?',
        title: 'Maximum Distance',
        description: 'Farthest distance to accept, in kilometers',
      ),
      GenerablePropertyInfo(
        fieldName: 'date',
        dartType: 'DateTime?',
        title: 'Date',
        description: 'The day of the visit',
      ),
    ],
  );
  const dayRange = GenerableInfo(
    className: 'DayRange',
    title: 'Day Range',
    properties: [
      GenerablePropertyInfo(
        fieldName: 'from',
        dartType: 'DateTime',
        title: 'From',
        description: 'The first day',
      ),
      GenerablePropertyInfo(
        fieldName: 'to',
        dartType: 'DateTime',
        title: 'To',
        description: 'The last day',
      ),
    ],
  );
  const itinerary = GenerableInfo(
    className: 'Itinerary',
    title: 'Itinerary',
    properties: [
      GenerablePropertyInfo(
        fieldName: 'range',
        dartType: 'DayRange',
        title: 'Range',
        description: 'The days to plan',
        generable: dayRange,
      ),
      GenerablePropertyInfo(
        fieldName: 'stops',
        dartType: 'List<PlaceSearch>?',
        title: 'Stops',
        description: 'What to visit',
        generable: placeSearch,
      ),
      GenerablePropertyInfo(
        fieldName: 'tabs',
        dartType: 'List<TabEnum>',
        title: 'Tabs',
        description: 'Where to show the result',
        enumCases: ['home', 'team', 'other'],
      ),
      GenerablePropertyInfo(
        fieldName: 'daysOff',
        dartType: 'List<DateTime>?',
        title: 'Days Off',
        description: 'Days without a visit',
      ),
      GenerablePropertyInfo(
        fieldName: 'budgets',
        dartType: 'List<int>',
        title: 'Budgets',
        description: 'The most to spend on each day, in yen',
      ),
    ],
  );
  const searchPlacesIntent = IntentInfo(
    className: 'SearchPlacesIntent',
    identifier: 'com.example.app.searchPlaces',
    title: 'Search Places',
    description: 'Finds places that match what the person asked for',
    implementation: IntentImplementationType.dart,
    tool: true,
    parameters: [
      IntentParamInfo(
        fieldName: 'search',
        dartType: 'PlaceSearch',
        title: 'Search',
        isOptional: false,
        generableInfo: placeSearch,
      ),
      IntentParamInfo(
        fieldName: 'days',
        dartType: 'DayRange?',
        title: 'Days',
        isOptional: true,
        generableInfo: dayRange,
      ),
      IntentParamInfo(
        fieldName: 'itinerary',
        dartType: 'Itinerary?',
        title: 'Itinerary',
        isOptional: true,
        generableInfo: itinerary,
      ),
    ],
  );

  // SF Symbol, asset catalog and image-less enum cases.
  const tabEnum = EnumInfo(
    className: 'TabEnum',
    identifier: 'com.example.app.tab',
    title: 'Tab',
    cases: [
      EnumCaseInfo(
        name: 'home',
        displayTitle: 'Home',
        systemImageName: 'house',
      ),
      EnumCaseInfo(name: 'team', displayTitle: 'Team', imageName: 'team'),
      EnumCaseInfo(name: 'other', displayTitle: 'Other'),
    ],
  );

  final intents = [
    renameBoardIntent,
    deleteBoardsIntent,
    showBoardIntent,
    dialogIntent,
    nativeIntent,
    playIntent,
    lookupIntent,
    watchListIntent,
    visitIntent,
    searchPlacesIntent,
  ];
  final entities = [
    productEntity,
    boardEntity,
    storeEntity,
    deviceEntity,
    teamEntity,
    movieEntity,
    showEntity,
    placeEntity,
    guideEntity,
  ];
  if (exportable) {
    final problems = checkAppSchemas(gen, intents: intents, entities: entities);
    if (problems.isNotEmpty) throw StateError(problems.join('\n'));
  }

  final swift = gen.generateAll(
    enums: const [tabEnum],
    intents: intents,
    entities: entities,
    unions: [searchResult],
    // #149: the provider plus its registerParameterUpdater() extension.
    shortcuts: const [
      AppShortcutInfo(
        intentClassName: 'AnnounceTaskIntent',
        phrases: ['Announce a task in {applicationName}'],
        shortTitle: 'Announce Task',
        systemImageName: 'megaphone',
      ),
      AppShortcutInfo(
        intentClassName: 'VisitPlaceIntent',
        phrases: [r'Visit {place} in {applicationName}'],
        shortTitle: 'Visit Place',
        systemImageName: 'mappin',
      ),
      AppShortcutInfo(
        intentClassName: 'ShowBoardIntent',
        phrases: ['Show a board in {applicationName}'],
        shortTitle: 'Show Board',
        systemImageName: 'rectangle',
      ),
    ],
  );

  File(out).writeAsStringSync('// GENERATED FOR VERIFICATION ONLY\n$swift\n');
  stdout.writeln('Wrote $out');
}
