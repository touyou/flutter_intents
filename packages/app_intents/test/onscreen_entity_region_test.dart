import 'package:app_intents/app_intents.dart';
import 'package:app_intents/app_intents_method_channel.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingPlatform extends MethodChannelAppIntents {
  final sent = <List<OnscreenEntity>>[];

  @override
  Future<void> setOnscreenEntities(List<OnscreenEntity> entities) async =>
      sent.add(entities);
}

const _type = 'com.example.TaskEntity';

Widget _row(int index, {bool isSelected = false}) => OnscreenEntityRegion(
  entityIdentifier: _type,
  entityId: 't$index',
  isSelected: isSelected,
  child: const SizedBox(height: 100, width: 800),
);

Widget _app(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(800, 600)),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

class _KeptAlive extends StatefulWidget {
  const _KeptAlive({required this.child});

  final Widget child;

  @override
  State<_KeptAlive> createState() => _KeptAliveState();
}

class _KeptAliveState extends State<_KeptAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

void main() {
  final iOS = TargetPlatformVariant.only(TargetPlatform.iOS);
  late AppIntentsPlatform original;
  late _RecordingPlatform platform;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    original = AppIntentsPlatform.instance;
    AppIntentsPlatform.instance = platform = _RecordingPlatform();
  });

  tearDown(() => AppIntentsPlatform.instance = original);

  Future<void> settle(WidgetTester tester) =>
      tester.pump(const Duration(milliseconds: 300));

  /// Leaves the tracker, which outlives a test, with nothing to watch.
  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  testWidgets('sends what is on screen, and nothing twice', (tester) async {
    await tester.pumpWidget(
      _app(Column(children: [_row(0), _row(1, isSelected: true)])),
    );
    await settle(tester);
    await tester.pump();
    await settle(tester);

    expect(platform.sent, [
      const [
        OnscreenEntity(
          entityIdentifier: _type,
          entityId: 't0',
          bounds: Rect.fromLTWH(0, 0, 800, 100),
        ),
        OnscreenEntity(
          entityIdentifier: _type,
          entityId: 't1',
          bounds: Rect.fromLTWH(0, 100, 800, 100),
          isSelected: true,
        ),
      ],
    ]);
    await unmount(tester);
  }, variant: iOS);

  testWidgets('follows a scroll and drops rows that left the screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        ListView(
          padding: EdgeInsets.zero,
          children: [for (var i = 0; i < 20; i++) _row(i)],
        ),
      ),
    );
    await settle(tester);
    expect(platform.sent.last.first.entityId, 't0');
    expect(platform.sent.last, hasLength(6));

    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();
    await settle(tester);

    expect(platform.sent.last.first.entityId, isNot('t0'));
    expect(
      platform.sent.last.every(
        (e) => e.bounds.top < 600 && e.bounds.bottom > 0,
      ),
      isTrue,
    );
    await unmount(tester);
  }, variant: iOS);

  testWidgets('reports only what the list itself shows', (tester) async {
    final controller = ScrollController(initialScrollOffset: 250);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 100),
          child: ListView(
            controller: controller,
            padding: EdgeInsets.zero,
            children: [for (var i = 0; i < 20; i++) _row(i)],
          ),
        ),
      ),
    );
    await settle(tester);

    expect(
      {for (final e in platform.sent.last) e.entityId: e.bounds},
      {
        't2': const Rect.fromLTRB(0, 100, 800, 150),
        't3': const Rect.fromLTRB(0, 150, 800, 250),
        't4': const Rect.fromLTRB(0, 250, 800, 350),
        't5': const Rect.fromLTRB(0, 350, 800, 450),
        't6': const Rect.fromLTRB(0, 450, 800, 500),
      },
    );
    await unmount(tester);
  }, variant: iOS);

  testWidgets('leaves out a row that is only kept alive', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        ListView(
          controller: controller,
          padding: EdgeInsets.zero,
          children: [
            _KeptAlive(child: _row(0)),
            for (var i = 1; i < 40; i++) _row(i),
          ],
        ),
      ),
    );
    controller.jumpTo(2000);
    await tester.pump();
    await settle(tester);

    expect(find.byType(_KeptAlive, skipOffstage: false), findsOneWidget);
    expect(platform.sent.last.map((e) => e.entityId), isNot(contains('t0')));
    await unmount(tester);
  }, variant: iOS);

  testWidgets('leaves out a route that an outer route covers', (tester) async {
    final outer = GlobalKey<NavigatorState>();
    PageRoute<void> page(Widget child) => PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => child,
    );
    await tester.pumpWidget(
      _app(
        Navigator(
          key: outer,
          onGenerateRoute: (_) =>
              page(Navigator(onGenerateRoute: (_) => page(_row(0)))),
        ),
      ),
    );
    await settle(tester);
    expect(platform.sent.last, hasLength(1));

    outer.currentState!.push(page(_row(1)));
    await tester.pump();
    await tester.pump();
    await settle(tester);
    expect(platform.sent.last.map((e) => e.entityId), ['t1']);

    outer.currentState!.pop();
    await tester.pump();
    await tester.pump();
    await settle(tester);
    expect(platform.sent.last.map((e) => e.entityId), ['t0']);
    await unmount(tester);
  }, variant: iOS);

  testWidgets('leaves out a hidden region', (tester) async {
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            Visibility.maintain(visible: false, child: _row(0)),
            _row(1),
          ],
        ),
      ),
    );
    await settle(tester);

    expect(platform.sent.last.map((e) => e.entityId), ['t1']);
    await unmount(tester);
  }, variant: iOS);

  testWidgets('clears the list when the last region goes', (tester) async {
    await tester.pumpWidget(_app(_row(0)));
    await settle(tester);
    await unmount(tester);

    expect(platform.sent.last, isEmpty);
  }, variant: iOS);

  testWidgets('sends nothing on Android', (tester) async {
    await tester.pumpWidget(_app(_row(0)));
    await settle(tester);

    expect(platform.sent, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
