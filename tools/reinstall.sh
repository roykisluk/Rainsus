#!/bin/bash
# Rebuilds Rainsus from main on GitHub and installs it on the iPhone, so the free account's 7-day profiles never run out.
# A copy of Carrel's tools/reinstall.sh. Run twice a day by launchd (a phone is often out of reach at one of the two
# times). When the iPhone can't be reached it fails quietly, until 2 days or less are left: then it notifies.
# `tools/reinstall.sh --install` (run from the repository) copies this script and app/Local.xcconfig and clones the
# repository to ~/.local/state/rainsus/ and writes the launchd job, which runs that copy: launchd may not read the
# Downloads folder. Run --install again after changing this script or Local.xcconfig.
# The iPhone's UDID goes in ~/.config/rainsus/device (a UDID as `devicectl list devices` prints it).
set -uo pipefail
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin
CONF=~/.config/rainsus STATE=~/.local/state/rainsus
SRC=$STATE/src/Rainsus
APP=$SRC/app/build.noindex/Build/Products/Release-iphoneos/Rainsus.app
WIDGET=$APP/PlugIns/RainsusWidget.appex
# Optional: a script that makes a device visible over Tailscale while this one runs (Xcode finds devices only on its own network;
# how: https://dev.to/kvnpt/how-to-remotely-iterate-deploy-your-sideloaded-ios-apps-over-tailnet-jak). Without it, nothing changes.
BRIDGE=~/.local/state/device-bridge/bridge.py
PLIST=~/Library/LaunchAgents/app.rainsus.reinstall.plist
mkdir -p "$CONF" "$STATE/src"

if [ "${1:-}" = --install ]; then   # 11:40 and 21:40 (Margin's runs at 11:00, Carrel's at 11:20); launchd runs a time missed in sleep on wake
  REPO=$(cd "$(dirname "$0")/.." && pwd)
  [ -f "$CONF/device" ] || { echo "Put the iPhone's UDID in ~/.config/rainsus/device first" >&2; exit 1; }
  cp "$0" "$STATE/reinstall.sh" && cp "$REPO/app/Local.xcconfig" "$CONF/" || exit 1
  [ -d "$SRC" ] || git clone -q "$(git -C "$REPO" remote get-url origin)" "$SRC" || exit 1
  cat > "$PLIST" <<PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>app.rainsus.reinstall</string>
  <key>ProgramArguments</key><array><string>$STATE/reinstall.sh</string></array>
  <key>StartCalendarInterval</key><array>
    <dict><key>Hour</key><integer>11</integer><key>Minute</key><integer>40</integer></dict>
    <dict><key>Hour</key><integer>21</integer><key>Minute</key><integer>40</integer></dict>
  </array>
  <key>StandardOutPath</key><string>$STATE/launchd.log</string>
  <key>StandardErrorPath</key><string>$STATE/launchd.log</string>
</dict></plist>
PLISTEOF
  launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null
  launchctl bootstrap "gui/$(id -u)" "$PLIST" && echo "launchd job installed: daily at 11:40 and 21:40"
  exit
fi

# While the Mac is locked, macOS does not let Xcode read its login from the keychain: it says "No Accounts", and can make no new profile.
locked() { /usr/sbin/ioreg -n Root -d1 -a | grep -A1 CGSSessionScreenIsLocked | grep -q '<true/>'; }
# The work is done by a second copy of this script. When that one ends with 75 (no new profile, as the Mac is locked), this one waits for
# the Mac to be unlocked and starts it again; meanwhile nothing holds the bridge, which other apps' jobs use too.
if [ "${1:-}" != --once ]; then
  "$0" --once; code=$?
  [ $code = 75 ] || exit $code
  for _ in $(seq 540); do   # 9 hours: then the next run is near
    locked || exec "$0" --once
    sleep 60
  done
  exit 1
fi

LOCKED="The Mac is locked, so Xcode cannot make new profiles: unlock it, and they are made"
log() { echo "$(date '+%F %T') $*" >> "$STATE/reinstall.log"; }
secs() { TZ=UTC date -j -f %Y-%m-%dT%H:%M:%SZ "$1" +%s; }   # a profile's ExpirationDate
days_left() { local e; e=$(cat "$STATE/expiry" 2>/dev/null) && echo $(( ($(secs "$e") - $(date +%s)) / 86400 )) || echo 0; }
fail() {
  local left; left=$(days_left)
  log "failed ($left days left): $1"
  if [ "$left" -le 2 ]; then
    osascript -e "display notification \"$1\" with title \"Rainsus expires in $left day$([ "$left" = 1 ] || echo s)\" subtitle \"The reinstall failed\""
  fi
  exit 1
}
wait_for_unlock() { (fail "$LOCKED"); exit 75; }
# a build that failed: because of the lock, or for a reason of its own?
no_login() { locked && tail -n 300 "$STATE/build.log" | grep -q "No Accounts"; }
fail_build() { no_login && wait_for_unlock; fail "$1"; }
# profile FILE KEY: a key of the provisioning profile inside the app or the widget
profile() { security cms -D -i "$1" 2>/dev/null | plutil -extract "$2" raw - 2>/dev/null; }
build() {   # build DESTINATION; always lets Xcode make profiles and register the phone
  (cd "$SRC" && xcodegen -s app/project.yml && xcodebuild -project app/Rainsus.xcodeproj -scheme Rainsus \
    -destination "$1" -configuration Release -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
    -derivedDataPath app/build.noindex build) >> "$STATE/build.log" 2>&1
}
# With no device registered ("Your team has no devices") only a build that names the phone works: it registers it again.
build_any() { build generic/platform=iOS || build "id=$DEVICE"; }
left() { echo $(( $(secs "$(profile "$APP/embedded.mobileprovision" ExpirationDate)") - $(date +%s) )); }
widget_left() { echo $(( $(secs "$(profile "$WIDGET/embedded.mobileprovision" ExpirationDate)") - $(date +%s) )); }

DEVICE=$(cat "$CONF/device" 2>/dev/null) || fail "No iPhone set: put its UDID in ~/.config/rainsus/device"
[ ! -f "$BRIDGE" ] || /usr/bin/python3 "$BRIDGE" start "$DEVICE" $$ >> "$STATE/build.log" 2>&1
# The Mac can miss a device for a few seconds, so look up to 5 times.
for try in 1 2 3 4 5; do
  xcrun devicectl list devices 2>/dev/null | grep "$DEVICE" | grep -qwE "connected|available" && break
  [ $try = 5 ] && fail "The iPhone was not reachable: plug in the cable, or join a network where the Mac can see it"
  sleep 5
done

# Build main as pushed, never half-done work in the repository's own folder.
git -C "$SRC" fetch -q origin && git -C "$SRC" checkout -q --detach origin/main || fail "Could not fetch main from GitHub"
cp "$CONF/Local.xcconfig" "$SRC/app/" || fail "Local.xcconfig is missing: run tools/reinstall.sh --install"

build_any || fail_build "The build failed (see ~/.local/state/rainsus/build.log)"
# On a free account a device's registration lapses after 7 days too: if the app's profile does not name the phone,
# build naming it, which registers it again.
if ! security cms -D -i "$APP/embedded.mobileprovision" 2>/dev/null | plutil -extract ProvisionedDevices xml1 -o - - | grep -q "$DEVICE"; then
  log "the app's profile does not name the phone: building for it"
  build "id=$DEVICE" || fail_build "The build failed (see ~/.local/state/rainsus/build.log)"
fi
# Xcode may reuse profiles made days ago: if either has under 6 days left, put both aside and build again. When no new ones can be
# made (Xcode is signed out, say), the old ones go back, and new work is still installed with them. The same while the Mac is locked.
STALE=
if [ "$(left)" -lt $((6 * 86400)) ] || [ "$(widget_left)" -lt $((6 * 86400)) ]; then
  STALE=1; locked && STALE=locked
fi
if [ "$STALE" = 1 ]; then
  log "a profile has under 6 days left: making new ones"
  profiles=~/Library/Developer/Xcode/UserData/Provisioning\ Profiles
  mkdir -p "$STATE/old"
  for f in "$APP" "$WIDGET"; do
    mv "$profiles/$(profile "$f/embedded.mobileprovision" UUID).mobileprovision" "$STATE/old/"
  done
  if build_any; then STALE=
  else
    no_login && STALE=locked
    mv "$STATE"/old/*.mobileprovision "$profiles/"
    build_any || fail "The build failed (see ~/.local/state/rainsus/build.log)"
  fi
  rm -rf "$STATE/old"
fi
# the earlier of the two expiries
a=$(profile "$APP/embedded.mobileprovision" ExpirationDate) w=$(profile "$WIDGET/embedded.mobileprovision" ExpirationDate)
expiry=$([ "$(secs "$a")" -le "$(secs "$w")" ] && echo "$a" || echo "$w")
# On weak Wi-Fi most tries fail at once and a later one goes through, so try up to 6 times.
for try in 1 2 3 4 5 6; do
  xcrun devicectl device install app --device "$DEVICE" "$APP" --timeout 120 >> "$STATE/build.log" 2>&1 && break
  [ $try = 6 ] && fail "Installing failed 6 times: move the iPhone closer to the router (see ~/.local/state/rainsus/build.log)"
  sleep 5
done
echo "$expiry" > "$STATE/expiry"
log "installed main $(git -C "$SRC" rev-parse --short HEAD); the app now runs until $expiry"
[ "$STALE" != locked ] || wait_for_unlock
[ -z "$STALE" ] || fail "No new profile: is Xcode signed in? (see ~/.local/state/rainsus/build.log)"
