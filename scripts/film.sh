#!/bin/bash
# Films Kudzu being used, on a GitHub Mac; see film.swift. The newest release, or with BUILD=true
# this very code.
# Names of scenes choose which.
# It changes the Mac's settings and privacy permissions, so it only runs there.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "This takes over the screen and mouse. It only runs on GitHub's own Macs." >&2; exit 1
fi
OUT="$PWD/build/film"; mkdir -p "$OUT"
ID=app.desktopjungle.DesktopJungle
sw_vers; uname -m

swiftc -O scripts/film.swift -o build/film-driver &
if [ "${BUILD:-}" = true ]; then
  KEEP_PERMISSIONS=1 ./scripts/build-app.sh | tail -2
  ditto build/Kudzu.app /Applications/Kudzu.app
else
  curl -fsSL --retry 3 -o build/Kudzu.dmg https://github.com/G-Lifshitz/kudzu/releases/latest/download/Kudzu.dmg
  hdiutil attach -quiet -nobrowse -mountpoint build/dmg build/Kudzu.dmg
  ditto build/dmg/Kudzu.app /Applications/Kudzu.app
  hdiutil detach -quiet build/dmg
fi
echo "Kudzu $(defaults read /Applications/Kudzu.app/Contents/Info CFBundleShortVersionString)$([ "${BUILD:-}" = true ] && echo ", built from $(git rev-parse --short HEAD)")"
wait $!

# What someone would allow in System Settings, as in hands-on.sh.
allow() { # database, permission, bundle id or path, 0 for a bundle id and 1 for a path, controlled app
  for _ in 1 2 3 4 5; do
    sudo sqlite3 -cmd ".timeout 10000" "$1" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier) VALUES ('$2', '$3', $4, 2, 3, 1, '${5:-UNUSED}');" && return
    sleep 1
  done
  return 1
}
ALL="/Library/Application Support/com.apple.TCC/TCC.db"; MINE="$HOME$ALL"
allow "$ALL" kTCCServiceAccessibility $ID 0
allow "$ALL" kTCCServiceScreenCapture /bin/bash 1
allow "$ALL" kTCCServiceScreenCapture "$PWD/build/film-driver" 1
allow "$MINE" kTCCServiceSystemPolicyDesktopFolder $ID 0
allow "$MINE" kTCCServiceAppleEvents /usr/bin/osascript 1 com.apple.finder
allow "$MINE" kTCCServiceAppleEvents /bin/bash 1 com.apple.finder
sudo killall tccd || true

defaults write com.apple.finder DesktopViewSettings -dict GroupBy None
defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool false
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false
defaults write com.apple.universalaccess reduceMotion -bool false || true
# The film is watched on a phone.
defaults write com.apple.universalaccess mouseDriverCursorSize -float 1.5 || echo "The pointer stays small"
# Its settings only stick once it has been opened.
open -gja TextEdit; sleep 4; killall TextEdit || true; sleep 1
defaults write com.apple.TextEdit RichText -int 0
defaults write com.apple.TextEdit NSFixedPitchFont HelveticaNeue
defaults write com.apple.TextEdit NSFixedPitchFontSize -int 19
defaults write com.apple.TextEdit WidthInChars -int 38
defaults write com.apple.TextEdit HeightInChars -int 11
defaults write com.apple.TextEdit NSShowAppCentricOpenPanelInsteadOfUntitledFile -bool false
defaults write com.apple.TextEdit CheckSpellingWhileTyping -bool false
defaults write -g NSAutomaticCapitalizationEnabled -bool false
defaults write -g NSAutomaticInlinePredictionEnabled -bool false
case "$*" in desktop|beach|styles|share|one|vines)
  # An ordinary Dock, with the app in it.
  tile() { echo "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>$1</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>"; }
  for _ in 1 2 3; do
    tiles=()
    for a in /System/Applications/{Launchpad,Apps}.app /Applications/Safari.app /System/Applications/{Messages,Mail,Maps,Photos,FaceTime,Calendar,Reminders,Notes,Music,"App Store","System Settings"}.app /Applications/Kudzu.app; do
      [ -e "$a" ] && tiles+=("$(tile "$a")")
    done
    defaults write com.apple.dock persistent-apps -array "${tiles[@]}"
    defaults write com.apple.dock persistent-others -array
    defaults write com.apple.dock show-recents -bool false
    defaults write com.apple.dock tilesize -int 50
    killall Dock || true; sleep 8
    defaults read com.apple.dock persistent-apps | grep -q Kudzu && break
  done
  clang -fobjc-arc -framework Cocoa scripts/screen.m -o build/screen
  # Where it's daytime while these Macs' clocks say it's late.
  case $(date -u +%H) in 1[4-9]) zone=America/New_York;; 2*) zone=Pacific/Honolulu;; 0[0-7]) zone=Asia/Tokyo;; *) zone=Europe/Madrid;; esac
  sudo systemsetup -settimezone $zone || true; date
  # Twice as sharp, and again as large as it's shown in case this Mac couldn't keep up.
  for sharp in 2 1; do
    # Or it opens again what was open last time, and then that's a file somebody uses.
    defaults write -g NSQuitAlwaysKeepsWindows -bool false
    rm -rf "$HOME/Library/Saved Application State/com.apple.TextEdit.savedState" "$HOME/Library/Containers/com.apple.TextEdit/Data/Library/Saved Application State" || true
    ./build/screen 1512 944 $sharp & screen=$!; sleep 8
    killall Finder SystemUIServer || true; sleep 6
    SHARP=$sharp ./build/film-driver "$OUT" "$1" || true
    kill $screen; sleep 4
  done
  exit;;
esac
# A full Dock would cover the ground. On a Mac that has just started it puts its own things back, so look again.
for _ in 1 2 3 4; do
  defaults write com.apple.dock persistent-apps -array
  defaults write com.apple.dock persistent-others -array
  defaults write com.apple.dock show-recents -bool false
  defaults write com.apple.dock tilesize -int 32
  killall Dock || true; sleep 8
  defaults read com.apple.dock persistent-apps | grep -q tile-type || break
done
killall Finder SystemUIServer || true
sleep 6
./build/film-driver "$OUT" "$@"
