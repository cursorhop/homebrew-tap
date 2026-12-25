#!/bin/bash
# Tests the CursorHop cask on a Mac from a throwaway local tap. Nothing is
# pushed anywhere. The same script runs in the tap's GitHub workflow.
#
#   bash test-cask.sh            # style, audit, livecheck, download both disk images
#   bash test-cask.sh --install  # also install, check, and uninstall
#
# The cask is Casks/cursorhop.rb beside this script, or the file in CASK_FILE.
# --install refuses to run while /Applications/CursorHop-App.app exists, so it
# never replaces a copy you use. The local tap is removed at the end.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
cask_src="${CASK_FILE:-$here/Casks/cursorhop.rb}"
tap="cursorhop-test/local"
cask="$tap/cursorhop"
install=0
[[ "${1:-}" == "--install" ]] && install=1

command -v brew >/dev/null || { echo "Homebrew is not installed."; exit 1; }
[[ -f "$cask_src" ]] || { echo "Missing $cask_src."; exit 1; }
if [[ $install -eq 1 && -e /Applications/CursorHop-App.app ]]; then
  echo "/Applications/CursorHop-App.app exists. Move it away first, or run without --install."
  exit 1
fi

failures=0
step() { echo; echo "== $*"; }
check() { if "$@"; then echo "ok"; else echo "FAILED: $*"; failures=$((failures + 1)); fi; }

cleanup() { brew untap "$tap" >/dev/null 2>&1 || true; }
trap cleanup EXIT

step "Homebrew $(brew --version | head -1)"
brew untap "$tap" >/dev/null 2>&1 || true
brew tap-new --no-git "$tap" >/dev/null
tap_dir="$(brew --repository)/Library/Taps/cursorhop-test/homebrew-local"
mkdir -p "$tap_dir/Casks"
cp "$cask_src" "$tap_dir/Casks/cursorhop.rb"
# Homebrew 6 and later run code from a third-party tap only once it is trusted.
if brew trust --help >/dev/null 2>&1; then
  brew trust "$tap"
fi

step "brew style"
check brew style --cask "$cask"

step "brew audit --strict --online (read any problem it lists; a signing or notarization line is expected)"
brew audit --cask --strict --online "$cask" || echo "audit listed problems: not counted as a failure, read them above"

step "brew livecheck (should print the version in latest-mac.yml)"
check brew livecheck --cask "$cask"

step "download and sha256 check, both processors"
check brew fetch --cask --force --arch=arm "$cask"
check brew fetch --cask --force --arch=intel "$cask"

if [[ $install -eq 1 ]]; then
  step "brew install --cask"
  check brew install --cask "$cask"
  app=/Applications/CursorHop-App.app
  exe="$app/Contents/MacOS/CursorHop-App"
  step "the installed app matches this Mac's processor ($(uname -m))"
  archs="$(lipo -archs "$exe")"
  echo "app: $archs"
  check test "$archs" = "$(uname -m)"
  step "the installed version"
  /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist"
  step "macOS still guards the first open (quarantine set, Gatekeeper says rejected)"
  xattr -p com.apple.quarantine "$app" || echo "no quarantine attribute (unexpected)"
  spctl --assess --type execute -vv "$app" 2>&1 || true
  answer=s
  if [[ -t 0 ]]; then
    echo
    echo "Now open CursorHop from Applications. Expect the block, then"
    echo "System Settings > Privacy & Security > Open Anyway. When CursorHop is"
    read -r -p "running, press Return here (or type s and Return to skip)... " answer || answer=s
  else
    echo "No terminal (CI): the first-open steps need a person and were skipped."
  fi
  if [[ "$answer" != "s" ]]; then
    step "the running app is not translocated (its updater needs the real path)"
    path="$(ps -axo comm= | grep '/CursorHop-App.app/Contents/MacOS/CursorHop-App$' | head -1 || true)"
    echo "running from: ${path:-not running}"
    check test -n "$path"
    if [[ -n "$path" ]]; then check test "${path#*AppTranslocation}" = "$path"; fi
  fi
  step "brew uninstall --cask (quits the app first)"
  check brew uninstall --cask "$cask"
  check test ! -e "$app"
fi

echo
if [[ $failures -eq 0 ]]; then echo "All checks passed."; else echo "$failures check(s) failed."; fi
exit $failures
