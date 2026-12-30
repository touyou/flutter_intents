#!/bin/bash
# Builds each variant as a real app target and prints a one-line verdict + errors.
cd "$(dirname "$0")"
mkdir -p out
xcodebuild -version
for f in ${@:-variants/*.swift}; do
  n=$(basename "$f" .swift)
  cp "$f" App/Variant.swift; c="DEBUG APP_INTENTS_WWDC26"; case $n in *_stable) c=DEBUG;; esac
  rm -rf dd/Build/Products/Debug-iphonesimulator/App.app
  if xcodebuild build -project App.xcodeproj -scheme App -destination 'generic/platform=iOS Simulator' -derivedDataPath dd CODE_SIGNING_ALLOWED=NO SWIFT_ACTIVE_COMPILATION_CONDITIONS="$c" >out/$n.log 2>&1; then v=PASS; else v=FAIL; bad=1; fi
  echo "### $v $n"
  grep -E "error:|warning: .*(chema|ntent|ntit)|note: .*chema" out/$n.log | sed "s#$PWD/##g" | sort -u | head -12
  m=$(find dd/Build/Products -path '*App.app/Metadata.appintents/extract.actionsdata' | head -1)
  if [ -n "$m" ]; then python3 - "$m" <<'P'
import json,sys
d=json.load(open(sys.argv[1]))
print('   shortcuts:',len(d.get('autoShortcuts',[])),[x.get('actionIdentifier') for x in d.get('autoShortcuts',[])])
print('   metadata: actions=%s entities=%s'%(list(d.get('actions',{})),list(d.get('entities',{}))))
P
  cp "$m" out/$n.json
  case $n in t0*|x*) for l in en ja; do echo "   -- analyzer $l"; xcrun sirimetadataanalyzer "$m" --language $l 2>&1 | head -60 | sed 's/^/   /'; done;; esac
  else echo "   metadata: none"; fi
done
exit ${bad:-0}
