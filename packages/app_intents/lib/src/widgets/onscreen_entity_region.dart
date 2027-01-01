import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../app_intents_platform_interface.dart';
import '../models/onscreen_entity.dart';

/// Marks the part of the screen that shows one entity, so Siri can find it when
/// someone refers to what they see ("this", "the second one").
///
/// Wrap each row of a list, or the body of a screen about one entity:
///
/// ```dart
/// OnscreenEntityRegion(
///   entityIdentifier: 'com.example.app.TaskEntity',
///   entityId: task.id,
///   child: TaskTile(task: task),
/// )
/// ```
///
/// A region reports the part of itself that nothing around it clips away, and
/// nothing while it is scrolled away, hidden or not on the current route. It
/// cannot tell when a sibling is painted over it. iOS 18.4+, in an app built with
/// Xcode 27 or later; elsewhere it only builds [child]. Needs the generated
/// `registerOnscreenEntities()` in AppDelegate.
class OnscreenEntityRegion extends StatefulWidget {
  /// Creates a region.
  const OnscreenEntityRegion({
    super.key,
    required this.entityIdentifier,
    required this.entityId,
    this.isSelected = false,
    required this.child,
  });

  /// The `@EntitySpec` identifier of the entity's type.
  final String entityIdentifier;

  /// The entity's own id.
  final String entityId;

  /// Whether the person has selected the entity.
  final bool isSelected;

  /// What shows the entity.
  final Widget child;

  @override
  State<OnscreenEntityRegion> createState() => _OnscreenEntityRegionState();
}

class _OnscreenEntityRegionState extends State<OnscreenEntityRegion> {
  bool _isShowing = true;
  Size _screen = Size.zero;

  @override
  void initState() {
    super.initState();
    _OnscreenEntityTracker.instance.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Tickers stop for everything under an opaque route, which `isCurrent`
    // misses when that route is on an outer navigator.
    _isShowing =
        (ModalRoute.of(context)?.isCurrent ?? true) &&
        TickerMode.valuesOf(context).enabled &&
        Visibility.of(context);
    _screen = MediaQuery.sizeOf(context);
  }

  @override
  void dispose() {
    _OnscreenEntityTracker.instance.remove(this);
    super.dispose();
  }

  OnscreenEntity? get _entity {
    final box = context.findRenderObject();
    if (!_isShowing || box is! RenderBox || !box.hasSize) return null;
    final bounds = _visibleBounds(box)?.intersect(Offset.zero & _screen);
    if (bounds == null || bounds.isEmpty) return null;
    return OnscreenEntity(
      entityIdentifier: widget.entityIdentifier,
      entityId: widget.entityId,
      bounds: bounds,
      isSelected: widget.isSelected,
    );
  }

  /// The part of [box] that no ancestor clips away, in the view's coordinates.
  /// A list lays out rows beyond its edges, so being on the screen is not enough.
  static Rect? _visibleBounds(RenderBox box) {
    var bounds = Offset.zero & box.size;
    RenderObject child = box;
    while (true) {
      final parent = child.parent;
      if (parent == null || parent is RenderView) return bounds;
      if (!parent.paintsChild(child)) return null;
      final transform = Matrix4.identity();
      parent.applyPaintTransform(child, transform);
      bounds = MatrixUtils.transformRect(transform, bounds);
      final clip = parent.describeApproximatePaintClip(child);
      if (clip != null) bounds = bounds.intersect(clip);
      if (bounds.isEmpty) return null;
      child = parent;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Sends the regions' places to the platform.
///
/// Anything that moves a region (a scroll, a rebuild, a route change) draws a
/// frame, so this looks after frames instead of listening to each cause. The
/// delay keeps a scroll from sending on every frame.
class _OnscreenEntityTracker {
  _OnscreenEntityTracker._();

  static final instance = _OnscreenEntityTracker._();

  static const _delay = Duration(milliseconds: 300);

  final _regions = <_OnscreenEntityRegionState>{};
  var _sent = const <OnscreenEntity>[];
  var _isWatching = false;
  Timer? _pending;

  void add(_OnscreenEntityRegionState region) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    _regions.add(region);
    _watchFrames();
  }

  void remove(_OnscreenEntityRegionState region) {
    if (_regions.remove(region) && _regions.isEmpty) {
      _send();
    }
  }

  void _watchFrames() {
    if (_isWatching) return;
    _isWatching = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isWatching = false;
      if (_regions.isEmpty) return;
      _pending ??= Timer(_delay, _send);
      _watchFrames();
    });
  }

  void _send() {
    _pending?.cancel();
    _pending = null;
    final entities = [for (final region in _regions) ?region._entity];
    if (listEquals(entities, _sent)) return;
    _sent = entities;
    AppIntentsPlatform.instance.setOnscreenEntities(entities);
  }
}
