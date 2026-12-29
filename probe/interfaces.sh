#!/bin/bash
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path); echo "$SDK"
for f in AppIntents _AppIntents_SwiftUI _AppIntents_UIKit; do
  i=$(find "$SDK/System/Library" "$SDK/System/Cryptexes" -path "*$f.swiftmodule/arm64-apple-ios-simulator.swiftinterface" 2>/dev/null | head -1); echo "== $f $i"
  grep -n -E -A3 "struct EntityIdentifier|protocol SnippetRepresentableEntity|struct CardSnippet|appEntityUIElementProvider|struct AppEntityUIElement|authenticationPolicy: |protocol EntitySnippetContent|var appEntityIdentifier" "$i" 2>/dev/null | head -120
done
xcrun --find sirimetadataanalyzer && xcrun sirimetadataanalyzer --help
xcrun --find appintentsmetadataprocessor && xcrun appintentsmetadataprocessor --help 2>&1 | head -60
grep -n "class SMA\|SMA" /dev/null
true
