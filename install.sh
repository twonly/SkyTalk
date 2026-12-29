#!/bin/bash
# SkyTalk installer for macOS. No administrator access, no key input.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
umask 077
version=1.3.0
checksum=2e40b226f41c078ffe6e142ea58a29cb055e7584f7765b0c06e88e6f8bb90208
base="https://github.com/twonly/SkyTalk/releases/download/v$version"
id=io.github.twonly.SkyTalk
provider=""
mode=binary
launch=1
while (($#)); do
  case "$1" in
    --from-source) mode=source ;;
    --no-open) launch=0 ;;
    --provider)
      shift
      case "${1:-}" in
        doubao|qwen|minimax|openai|elevenlabs|compatible) provider=$1 ;;
        *) echo "Unknown provider" >&2; exit 2 ;;
      esac ;;
    --help) echo "install.sh [--from-source] [--no-open] [--provider doubao|qwen|minimax|openai|elevenlabs|compatible]"; exit 0 ;;
    *) echo "Unknown option. Use --help. Never pass API keys as arguments." >&2; exit 2 ;;
  esac
  shift
done
[[ $(uname -s) == Darwin && $(sw_vers -productVersion | cut -d. -f1) -ge 14 ]] || {
  echo "SkyTalk needs macOS 14 or later." >&2; exit 1; }
[[ $EUID != 0 ]] || { echo "Please run as your regular macOS user." >&2; exit 1; }
dir="${HOME:?}/Applications"
dest="$dir/SkyTalk.app"
mkdir -p "$dir"
if [[ -L "$dest" || ( -e "$dest" && ! -d "$dest" ) ]]; then
  echo "Unexpected target. Left untouched." >&2; exit 1
fi
if [[ -d "$dest" ]]; then
  [[ $(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist") == "$id" ]] || {
    echo "Another app occupies the destination. Left untouched." >&2; exit 1; }
  if pgrep -x SkyTalk >/dev/null; then
    echo "SkyTalk is running. Quit SkyTalk from its menu before updating." >&2; exit 1
  fi
fi
stage=$(mktemp -d "$dir/.skytalk.XXXXXXXX")
cleanup() { if [[ -d "$stage" ]]; then rm -rf -- "$stage"; fi; }
trap cleanup EXIT
if [[ "$mode" == source ]]; then
  root=$(cd "$(dirname "$0")" && pwd)
  "$root/build.sh"
  ditto --norsrc "$root/.build/SkyTalk.app" "$stage/SkyTalk.app"
else
  curl --fail --show-error --location --silent --proto '=https' --proto-redir '=https' \
    --connect-timeout 15 --max-time 150 --retry 2 "$base/SkyTalk-$version-macOS.zip" -o "$stage/package.zip"
  actual=$(shasum -a 256 "$stage/package.zip" | awk '{print $1}')
  [[ "$checksum" == "$actual" ]] || { echo "Checksum mismatch. Nothing installed." >&2; exit 1; }
  ditto -x -k "$stage/package.zip" "$stage"
fi
app="$stage/SkyTalk.app"
codesign --verify --deep --strict "$app"
[[ $(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist") == "$id" ]]
[[ $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]]
[[ -x "$app/Contents/MacOS/SkyTalk" ]]
backup=""
if [[ -d "$dest" ]]; then
  backup=$(mktemp -d "$dir/.skytalk-backup.XXXXXXXX")
  mv "$dest" "$backup/SkyTalk.app"
  echo "Previous version kept in $backup"
fi
if ! mv "$app" "$dest"; then
  if [[ -n "$backup" ]]; then mv "$backup/SkyTalk.app" "$dest"; fi
  exit 1
fi
echo "Installed SkyTalk $version in $dest"
"$dest/Contents/MacOS/SkyTalk" --doctor
if [[ $launch == 1 ]]; then
  if [[ -n "$provider" ]]; then
    open "$dest" --args --setup --provider "$provider"
  else
    open "$dest"
  fi
fi
