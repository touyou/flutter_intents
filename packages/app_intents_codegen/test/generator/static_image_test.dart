import 'package:app_intents_codegen/src/generator/static_image.dart';
import 'package:test/test.dart';

void main() {
  test('returns null when no image is declared', () {
    expect(staticImageArgument(), isNull);
  });

  test('escapes names so they stay a single-line Swift literal', () {
    const name = 'a\\b"c\nd\re\tf';
    const escaped = r'a\\b\"c\nd\re\tf';

    expect(
      staticImageArgument(systemName: name),
      'image: .init(systemName: "$escaped")',
    );
    expect(
      staticImageArgument(assetName: name),
      'image: .init(named: "$escaped", isTemplate: true)',
    );
  });
}
