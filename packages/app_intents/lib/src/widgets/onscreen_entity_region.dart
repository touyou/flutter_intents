import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../app_intents_platform_interface.dart';
import '../models/onscreen_entity.dart';

/// Marks the part of the screen that shows one entity, so Siri can find it when
/// someone refers to what they see ("this one", "the second one").
///
/// Wrap each row of a list:
///
/// ```dart
/// OnscreenEntityRegion(
///   entityIdentifier: 'com.example.app.TaskEntity',
///   entityId: task.id,
///   child: TaskTile(task: task),
/// )
/// ```
///
/// Regions on a covered route or in a hidden `Visibility` are left out. iOS
/// 18.4+; elsewhere it only builds [child]. Needs the generated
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
    _isShowing =
        (ModalRoute.of(context)?.isCurrent ?? true) && Visibility.of(context);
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
    final bounds = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    if (!bounds.overlaps(Offset.zero & _screen)) return null;
    return OnscreenEntity(
      entityIdentifier: widget.entityIdentifier,
      entityId: widget.entityId,
      bounds: bounds,
      isSelected: widget.isSelected,
    );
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
