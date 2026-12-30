import 'dart:ui' show Rect;

/// An entity and where it is on screen, for `AppIntents.setOnscreenEntities`.
class OnscreenEntity {
  /// Creates an onscreen entity.
  const OnscreenEntity({
    required this.entityIdentifier,
    required this.entityId,
    required this.bounds,
    this.isSelected = false,
  });

  /// The `@EntitySpec` identifier of the entity's type.
  final String entityIdentifier;

  /// The entity's own id.
  final String entityId;

  /// The place it is drawn, in logical pixels from the top left of the Flutter
  /// view (what `RenderBox.localToGlobal` returns).
  final Rect bounds;

  /// Whether the person has selected it.
  final bool isSelected;

  /// The form that crosses the MethodChannel.
  Map<String, dynamic> toMap() => {
    'entityIdentifier': entityIdentifier,
    'entityId': entityId,
    'bounds': [bounds.left, bounds.top, bounds.width, bounds.height],
    'isSelected': isSelected,
  };

  @override
  bool operator ==(Object other) =>
      other is OnscreenEntity &&
      other.entityIdentifier == entityIdentifier &&
      other.entityId == entityId &&
      other.bounds == bounds &&
      other.isSelected == isSelected;

  @override
  int get hashCode =>
      Object.hash(entityIdentifier, entityId, bounds, isSelected);
}
