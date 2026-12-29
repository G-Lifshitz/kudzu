#!/bin/bash
# Measures what Kudzu costs on a GitHub Mac, including what macOS spends drawing it; see measure.swift.
# It changes the Mac's settings and privacy permissions, so it only runs there.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "${GITHUB_ACTIONS:-}" != true ] || [ "${RUNNER_ENVIRONMENT:-}" != github-hosted ]; then
  echo "This takes over the desktop. It only runs on GitHub's own Macs." >&2; exit 1
fi
OUT="$PWD/build/measure"; mkdir -p "$OUT"
ID=app.desktopjungle.DesktopJungle

# What it ran on. The names of the graphics tell whether it draws in software.
{ sw_vers; uname -m; sysctl -n machdep.cpu.brand_string hw.ncpu hw.memsize kern.hv_vmm_present
  system_profiler SPDisplaysDataType; ioreg -r -c IOAccelerator -d 1 | grep -E 'IOClass|PerformanceStatistics' || true; } | tee "$OUT/mac.txt"

swiftc -O scripts/measure.swift -o build/measure-driver
KEEP_PERMISSIONS=1 ./scripts/build-app.sh | tail -2
ditto build/Kudzu.app /Applications/Kudzu.app
# The app as it is on main, to compare with on the same Mac.
if [[ "${KINDS:-}${EXTRA:-}" == *-main* ]]; then
  git fetch -q --depth 1 origin main && git worktree add -q build/before FETCH_HEAD
  (cd build/before && KEEP_PERMISSIONS=1 ./scripts/build-app.sh | tail -2)
  mkdir -p /Applications/Before; ditto build/before/build/Kudzu.app /Applications/Before/Kudzu.app
fi

# What someone would allow in System Settings.
allow() { # database, permission
  for _ in 1 2 3 4 5; do
    sudo sqlite3 -cmd ".timeout 10000" "$1" "INSERT OR REPLACE INTO access (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier) VALUES ('$2', '$ID', 0, 2, 3, 1, 'UNUSED');" && return
    sleep 1
  done
  return 1
}
ALL="/Library/Application Support/com.apple.TCC/TCC.db"
allow "$ALL" kTCCServiceAccessibility
allow "$HOME$ALL" kTCCServiceSystemPolicyDesktopFolder
sudo killall tccd || true

# As quiet as it gets.
sudo mdutil -a -i off >/dev/null || true
sudo pmset -a displaysleep 0 sleep 0 || true
defaults -currentHost write com.apple.screensaver idleTime -int 0
defaults write com.apple.finder DesktopViewSettings -dict GroupBy None
defaults write com.apple.universalaccess reduceMotion -bool false || echo "Reduce Motion stays as it is"
defaults write com.apple.dock persistent-apps -array
defaults write com.apple.dock show-recents -bool false
defaults write com.apple.dock tilesize -int 32
rm -rf "$HOME/Desktop/"*
for f in budget.txt photo.txt notes.txt; do echo hello > "$HOME/Desktop/$f"; done
mkdir -p "$HOME/Desktop/Old project" "$HOME/Desktop/Trip"
killall Finder Dock SystemUIServer || true

defaults write $ID setupDone -bool true
sleep 60   # macOS has a lot to do just after it starts
caffeinate -dis ./build/measure-driver "$OUT"
