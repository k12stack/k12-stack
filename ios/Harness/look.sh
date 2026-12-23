#!/bin/bash
# Cold launches of the real app on a simulator: before and after the fix, upright and sideways, on a slow start.
set +e
kind=$1; id=org.k12stack.app; built="$RUNNER_TEMP/dd/Build/Products/Debug-iphonesimulator/K12Stack.app"
udid=$(xcrun simctl list devices available -j | jq -r --arg k "$kind" '[.devices[][] | select(.name | startswith($k))][0].udid')
name=$(xcrun simctl list devices available -j | jq -r --arg u "$udid" '.devices[][] | select(.udid == $u) | .name')
b=$SECONDS; xcrun simctl boot "$udid"; xcrun simctl bootstatus "$udid" -b >/dev/null 2>&1
echo "::notice title=device::$name, started in $((SECONDS - b)) s"
xcrun simctl ui "$udid" appearance dark
one() { # turn old slow
  app="$RUNNER_TEMP/$1/K12Stack.app"
  if [ ! -d "$app" ]; then mkdir -p "$RUNNER_TEMP/$1"; cp -R "$built" "$app"
    if [ "$1" = side ]; then for k in "UISupportedInterfaceOrientations" "UISupportedInterfaceOrientations~ipad"; do
      /usr/libexec/PlistBuddy -c "Delete :$k" -c "Add :$k array" -c "Add :$k:0 string UIInterfaceOrientationLandscapeRight" "$app/Info.plist"; done; fi; fi
  xcrun simctl uninstall "$udid" $id 2>/dev/null; xcrun simctl install "$udid" "$app"
  docs="$(xcrun simctl get_app_container "$udid" $id data)/Documents"
  side=0; [ "$1" = side ] && side=1
  SIMCTL_CHILD_OLD=$2 SIMCTL_CHILD_SLOW=$3 SIMCTL_CHILD_SIDE=$side xcrun simctl launch "$udid" $id >/dev/null
  for _ in $(seq 150); do [ -e "$docs/film-up" ] && break; sleep 0.2; done
  t="$kind-$1-old$2-slow$3"
  xcrun simctl io "$udid" screenshot --type=jpeg "$RUNNER_TEMP/$t.jpg" >/dev/null 2>&1
  sleep $(( $3 + 4 ))
  echo "::notice title=log $t::$(head -c 3600 "$docs/probe.txt" | tr '\n' '|')"
  ios/Harness/small "$RUNNER_TEMP/$t.jpg" "$RUNNER_TEMP/$t-s.jpg" && echo "::notice title=pic $t::$(base64 -i "$RUNNER_TEMP/$t-s.jpg" | tr -d '\n')"
  xcrun simctl terminate "$udid" $id
}
one up 1 6; one up 0 6; one side 0 6; one side 1 6
xcrun simctl shutdown "$udid"
exit 0
