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

step "brew style (one note is expected: the postflight block is kept on purpose, because Homebrew's postflight_steps cannot remove the downloaded mark)"
style_out="$(brew style --cask "$cask" 2>&1)" && style_ok=1 || style_ok=0
echo "$style_out" | grep -E ': [CWEF]: ' || true
if [[ $style_ok -eq 1 ]]; then echo "ok"
elif echo "$style_out" | grep -q "Cask/InstallSteps" && [[ -z "$(echo "$style_out" | grep -E ': [CWEF]: ' | grep -v 'Cask/InstallSteps')" ]]; then echo "ok (only the expected postflight note)"
else echo "FAILED: brew style"; failures=$((failures + 1)); fi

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
  step "no downloaded mark left, so it opens straight away"
  check test -z "$(xattr -p com.apple.quarantine "$app" 2>/dev/null)"
  step "it opens and runs from Applications, not a translocated copy (its updater needs the real path)"
  open "$app" || true
  path=""
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    path="$(ps -axo comm= | grep '/CursorHop-App.app/Contents/MacOS/CursorHop-App$' | head -1 || true)"
    [[ -n "$path" ]] && break
    sleep 1
  done
  echo "running from: ${path:-not running}"
  check test -n "$path"
  if [[ -n "$path" ]]; then check test "${path#*AppTranslocation}" = "$path"; fi
  step "brew uninstall --cask (quits the app first)"
  check brew uninstall --cask "$cask"
  check test ! -e "$app"
fi

echo
if [[ $failures -eq 0 ]]; then echo "All checks passed."; else echo "$failures check(s) failed."; fi
exit $failures
