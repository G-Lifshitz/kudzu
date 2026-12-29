#!/bin/bash
# Installs Kudzu on a GitHub Mac and plays with it using a real mouse; see hands-on.swift.
# It changes the Mac's settings and privacy permissions, so it only runs there.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "This takes over the screen and mouse. It only runs on GitHub's own Macs." >&2; exit 1
fi
OUT="$PWD/build/hands-on"; mkdir -p "$OUT"
ID=app.desktopjungle.DesktopJungle
sw_vers; uname -m; csrutil status

swiftc -O scripts/hands-on.swift -o build/hands-on-driver &
KEEP_PERMISSIONS=1 ./scripts/build-app.sh | tail -2
wait $!
ditto build/Kudzu.app /Applications/Kudzu.app

# What someone would allow in System Settings.
allow() { # database, permission, bundle id or path, 0 for a bundle id and 1 for a path, controlled app
  for _ in 1 2 3 4 5; do
    sudo sqlite3 -cmd ".timeout 10000" "$1" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier) VALUES ('$2', '$3', $4, 2, 3, 1, '${5:-UNUSED}');" && return
    sleep 1
  done
  return 1
}
ALL="/Library/Application Support/com.apple.TCC/TCC.db"; MINE="$HOME$ALL"
allow "$ALL" kTCCServiceAccessibility $ID 0
allow "$MINE" kTCCServiceSystemPolicyDesktopFolder $ID 0
allow "$MINE" kTCCServiceAppleEvents /usr/bin/osascript 1 com.apple.finder
allow "$MINE" kTCCServiceAppleEvents /bin/bash 1 com.apple.finder
sudo killall tccd || true

defaults write com.apple.finder DesktopViewSettings -dict GroupBy None
defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool true
defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool true
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
defaults write com.apple.universalaccess reduceMotion -bool false || echo "Reduce Motion stays as it is"
defaults write com.apple.screencapture show-thumbnail -bool true
mkdir -p "$HOME/Pictures/Shots" "$HOME/Stacked"
defaults write com.apple.screencapture location "$HOME/Pictures/Shots"
echo stacked > "$HOME/Stacked/from the dock.txt"
# Some of these Macs have small screens, and a full Dock would cover all of the ground.
defaults write com.apple.dock persistent-apps -array
defaults write com.apple.dock show-recents -bool false
defaults write com.apple.dock tilesize -int 32
defaults write com.apple.dock persistent-others -array "<dict><key>tile-data</key><dict><key>arrangement</key><integer>1</integer><key>displayas</key><integer>0</integer><key>showas</key><integer>2</integer><key>file-type</key><integer>2</integer><key>file-label</key><string>Stacked</string><key>file-data</key><dict><key>_CFURLString</key><string>file://$HOME/Stacked/</string><key>_CFURLStringType</key><integer>15</integer></dict></dict><key>tile-type</key><string>directory-tile</string></dict>"
killall Finder Dock SystemUIServer || true
sleep 6

defaults write $ID setupDone -bool true
# These Macs are always busy, and then the animals rest. Everything else stays on.
defaults write $ID effectsOff -array heat
open --stdout "$OUT/kudzu.log" --stderr "$OUT/kudzu-errors.log" /Applications/Kudzu.app --args --debug
sleep 8
# For the last step, a password of its own to unlock the screen with. The Mac is thrown away afterwards.
WORD=$(uuidgen); export WORD
sudo dscl . -passwd "/Users/$USER" "$WORD" || unset WORD
defaults write com.apple.screensaver askForPassword -int 1
defaults write com.apple.screensaver askForPasswordDelay -int 0
./build/hands-on-driver "$OUT"
