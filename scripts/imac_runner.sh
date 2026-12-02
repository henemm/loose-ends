#!/bin/bash
# Own GitHub Actions runner on the iMac for the TestFlight run (#839).
#
#   scripts/imac_runner.sh status    # service, name and label, Xcode, free space, xcodegen/xcbeautify
#   scripts/imac_runner.sh install   # download, register (label imac-testflight, name imac), start as LaunchAgent
#   scripts/imac_runner.sh clean [--device-support]  # throwaway data only: simulators without a runtime;
#                                    # with the flag also DeviceSupport folders older than 90 days (#1039)
#
# Runs on the iMac itself, directly or through `ssh imac bash -s -- <command> < scripts/imac_runner.sh`.
# The registration token is short-lived; it comes from RUNNER_TOKEN or, if unset, from
# `gh api …/registration-token`. It is kept in a variable only, never printed or stored.
# Details: docs/reference/testflight.md, section "Eigener Runner auf dem iMac (#839)".
set -euo pipefail

REPO=henemm/loose-ends
DIR="$HOME/actions-runner-loose-ends"
NAME=imac
LABEL=imac-testflight
XCODE_DEV=/Applications/Xcode.app/Contents/Developer
export PATH="/opt/homebrew/bin:$PATH"

status() {
  if [ ! -d "$DIR" ]; then
    echo "runner: not installed ($DIR missing)"
  else
    echo "== service"
    (cd "$DIR" && ./svc.sh status) || echo "service: not installed"
    echo "== configuration"
    if [ -f "$DIR/.runner" ]; then
      python3 -c 'import json,sys; d=json.load(open(sys.argv[1], encoding="utf-8-sig")); print("name:", d.get("agentName")); print("url:", d.get("gitHubUrl"))' "$DIR/.runner"
    else
      echo "not configured (.runner missing)"
    fi
    echo "expected label: $LABEL"
  fi
  echo "== xcode"
  DEVELOPER_DIR="$XCODE_DEV" xcodebuild -version || echo "xcodebuild: not usable at $XCODE_DEV"
  echo "== free space"
  df -h "$HOME" | awk 'NR==1 || NR==2'
  echo "== time machine"
  time_machine
  echo "== tools"
  for tool in xcodegen xcbeautify; do
    command -v "$tool" || echo "$tool: missing"
  done
}

# Read only (#1039): local APFS snapshots hold deleted build waste until a backup completes.
time_machine() {
  local dates latest
  if dates=$(tmutil listlocalsnapshotdates / 2>/dev/null); then
    echo "local snapshots: $(printf '%s\n' "$dates" | tail -n +2 | awk 'NF' | wc -l | tr -d ' ')"
  else
    echo "local snapshots: unbekannt"
  fi
  if latest=$(tmutil latestbackup 2>/dev/null) && [ -n "$latest" ]; then
    latest=$(basename "$latest")
    echo "latest backup: ${latest%.backup}"
  else
    echo "latest backup: unbekannt"
  fi
}

free_gib() {
  df -Pk "$HOME" | awk 'NR==2 {printf "%.1f GiB", $4 / 1048576}'
}

# Only first-level folders of the two DeviceSupport folders, older than 90 days; symlinks are never followed.
clean_device_support() {
  local kind base folder
  for kind in iOS watchOS; do
    base="$HOME/Library/Developer/Xcode/$kind DeviceSupport"
    [ -d "$base" ] || continue
    while IFS= read -r -d '' folder; do
      rm -rf -- "$folder"
      echo "removed $folder"
    done < <(find "$base" -mindepth 1 -maxdepth 1 -type d -mtime +90 -print0)
  done
}

# #1039: throwaway data only. Never runtimes, snapshots, DerivedData, caches or anything else.
clean() {
  local device_support=0 arg rc
  for arg in "$@"; do
    case "$arg" in
      --device-support) device_support=1 ;;
      *) echo "clean: unknown argument: $arg" >&2; exit 2 ;;
    esac
  done
  echo "free before: $(free_gib)"
  if DEVELOPER_DIR="$XCODE_DEV" xcrun simctl delete unavailable; then
    echo "simctl delete unavailable: done"
  else
    rc=$?
    echo "simctl delete unavailable failed (exit $rc), continuing"
  fi
  if [ "$device_support" = 1 ]; then
    clean_device_support
  fi
  echo "free after: $(free_gib)"
}

install() {
  for tool in xcodegen xcbeautify; do
    command -v "$tool" >/dev/null || brew install "$tool"
  done
  mkdir -p "$DIR"
  cd "$DIR"
  if [ ! -x ./config.sh ]; then
    tag=$(gh api repos/actions/runner/releases/latest --jq .tag_name)
    version="${tag#v}"
    archive="actions-runner-osx-arm64-$version.tar.gz"
    curl -fsSL -o "$archive" "https://github.com/actions/runner/releases/download/$tag/$archive"
    tar xzf "$archive"
    rm -f "$archive"
  fi
  if [ -f .runner ]; then
    echo "already registered, registration skipped"
  else
    token="${RUNNER_TOKEN:-}"
    if [ -z "$token" ]; then
      token=$(gh api -X POST "repos/$REPO/actions/runners/registration-token" --jq .token)
    fi
    [ -n "$token" ] || { echo "no registration token" >&2; exit 1; }
    ./config.sh --unattended --url "https://github.com/$REPO" --token "$token" \
      --name "$NAME" --labels "$LABEL" --replace
    unset token
  fi
  # The LaunchAgent starts without the login shell's PATH; Homebrew's tools must come first.
  printf '%s\n' "/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin" > .path
  ./svc.sh install || echo "service already installed"
  ./svc.sh start
  status
}

case "${1:-}" in
  status) status ;;
  install) install ;;
  clean) shift; clean "$@" ;;
  *) echo "usage: $0 status|install|clean [--device-support]" >&2; exit 2 ;;
esac
