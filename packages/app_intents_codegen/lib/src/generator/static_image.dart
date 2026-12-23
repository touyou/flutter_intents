/// Builds the `image:` argument of a Swift `DisplayRepresentation` for an image
/// declared on an annotation, or `null` when none is declared.
///
/// [assetName] is looked up in the asset catalog, [systemName] is a system
/// SF Symbol. The analyzers reject declarations that set both.
String? staticImageArgument({String? assetName, String? systemName}) {
  if (systemName != null) {
    return 'image: .init(systemName: "${_escape(systemName)}")';
  }
  if (assetName != null) {
    return 'image: .init(named: "${_escape(assetName)}", isTemplate: true)';
  }
  return null;
}

String _escape(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('"', '\\"')
    .replaceAll('\n', '\\n')
    .replaceAll('\r', '\\r')
    .replaceAll('\t', '\\t');
