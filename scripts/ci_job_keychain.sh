#!/usr/bin/env bash
# Job-Schlüsselbund für den eigenen Runner auf dem iMac (#839 Schnitt 2).
#
# Der Anmelde-Schlüsselbund des Benutzers, unter dem der Runner läuft, ist gesperrt. Xcode legt beim Archivieren
# das Entwicklungszertifikat in den Standard-Schlüsselbund; damit das geht, ohne den Anmelde-Schlüsselbund zu
# entsperren oder zu verändern, bekommt jeder Job einen Wegwerf-Schlüsselbund als Standard und als ersten der
# Suchliste, nur von Archiv bis Export.
#
# #1037: in diesem Fenster steht der Anmelde-Schlüsselbund nicht in der Suchliste. Sonst wählt xcodebuild die
# Signier-Identität aus dem gesperrten Anmelde-Schlüsselbund, und codesign scheitert mit errSecInternalComponent.
#
#   heal     stellt nach einem abgebrochenen Lauf den Ausgangszustand her (Standard = Anmelde-Schlüsselbund,
#            kein le-job-* in der Suchliste, Anmelde-Schlüsselbund wieder hinten angehängt, falls er fehlt);
#            schreibt nichts, wenn nichts zu tun ist
#   prepare  heal, Sicherung von Standard und Suchliste nach $RUNNER_TEMP, Job-Schlüsselbund anlegen, entsperren,
#            als Standard setzen; Suchliste = Job-Schlüsselbund plus die gesicherte Liste ohne Anmelde-Schlüsselbund
#   restore  Standard und Suchliste aus der Sicherung (ohne Sicherung: heal), Job-Schlüsselbund löschen; scheitert
#            nur, wenn der Standard danach nicht der Anmelde-Schlüsselbund ist
#
# Angefasst wird nur ein Schlüsselbund namens le-job-*.keychain-db; der Anmelde-Schlüsselbund wird nie entsperrt,
# beschrieben oder gelöscht, nur seine Stelle in der Suchliste ändert sich. SECURITY ersetzt das Werkzeug `security` (Tests).
set -euo pipefail

SECURITY="${SECURITY:-security}"
LOGIN="$HOME/Library/Keychains/login.keychain-db"
TEMP_DIR="${RUNNER_TEMP:?RUNNER_TEMP must be set}"
BACKUP_DEFAULT="$TEMP_DIR/le-keychain-backup-default.txt"
BACKUP_LIST="$TEMP_DIR/le-keychain-backup-list.txt"
JOB_KEYCHAIN="$TEMP_DIR/le-job-${GITHUB_RUN_ID:-local}-${GITHUB_RUN_ATTEMPT:-1}-${GITHUB_JOB:-job}.keychain-db"

# `security` gibt Pfade eingerückt und in Anführungszeichen aus.
unquote() { sed -e 's/^[[:space:]]*"//' -e 's/"[[:space:]]*$//' -e '/^[[:space:]]*$/d'; }
current_default() { { "$SECURITY" default-keychain -d user 2>/dev/null || true; } | unquote | sed -n 1p; }
current_list() { { "$SECURITY" list-keychains -d user 2>/dev/null || true; } | unquote; }

is_job_keychain() { case "$(basename "$1")" in le-job-*.keychain-db) return 0 ;; *) return 1 ;; esac; }

is_stale_default() { # Standard, der nicht der Anmelde-Schlüsselbund ist und von einem Runner stammt oder fehlt
  local path="$1"
  [ "$path" = "$LOGIN" ] && return 1
  [ -z "$path" ] && return 0
  is_job_keychain "$path" && return 0
  case "$path" in "$TEMP_DIR"/*|*/_work/_temp/*) return 0 ;; esac
  [ -e "$path" ] || return 0
  return 1
}

heal() {
  local default entry dropped=0 has_login=0
  local keep=()
  default=$(current_default)
  if is_stale_default "$default"; then
    echo "Default keychain was '$default', setting it back to the login keychain"
    "$SECURITY" default-keychain -d user -s "$LOGIN"
  fi
  while IFS= read -r entry; do
    if is_job_keychain "$entry"; then dropped=1; else keep+=("$entry"); fi
    if [ "$entry" = "$LOGIN" ]; then has_login=1; fi
  done < <(current_list)
  if [ "$has_login" = 0 ]; then
    echo "Login keychain missing from the search list, appending it"
    keep+=("$LOGIN")
  fi
  if [ "$dropped" = 1 ] || [ "$has_login" = 0 ]; then
    echo "Repairing the search list"
    "$SECURITY" list-keychains -d user -s ${keep[@]+"${keep[@]}"}
  fi
}

prepare() {
  local password entry
  local list=()
  heal
  current_default > "$BACKUP_DEFAULT"
  current_list > "$BACKUP_LIST"
  while IFS= read -r entry; do
    if [ "$entry" != "$LOGIN" ]; then list+=("$entry"); fi   # #1037: Anmelde-Schlüsselbund nicht im Fenster
  done < "$BACKUP_LIST"
  password=$(od -An -tx1 -N24 /dev/urandom | tr -d ' \n')
  echo "::add-mask::$password"
  if [ -e "$JOB_KEYCHAIN" ]; then "$SECURITY" delete-keychain "$JOB_KEYCHAIN"; fi
  "$SECURITY" create-keychain -p "$password" "$JOB_KEYCHAIN"
  "$SECURITY" set-keychain-settings "$JOB_KEYCHAIN"   # ohne -t: kein Sperr-Zeitlimit während des Baus
  "$SECURITY" unlock-keychain -p "$password" "$JOB_KEYCHAIN"
  "$SECURITY" list-keychains -d user -s "$JOB_KEYCHAIN" ${list[@]+"${list[@]}"}
  "$SECURITY" default-keychain -d user -s "$JOB_KEYCHAIN"
  echo "Job keychain $(basename "$JOB_KEYCHAIN") is the default and first in the search list, login keychain left out"
}

restore() {
  local default entry path
  local list=()
  if [ -s "$BACKUP_DEFAULT" ] && [ -f "$BACKUP_LIST" ]; then
    default=$(sed -n 1p "$BACKUP_DEFAULT")
    while IFS= read -r entry; do list+=("$entry"); done < "$BACKUP_LIST"
    "$SECURITY" default-keychain -d user -s "$default" || echo "::warning::Could not set the default keychain back"
    "$SECURITY" list-keychains -d user -s ${list[@]+"${list[@]}"} || echo "::warning::Could not set the search list back"
  else
    echo "No keychain backup in RUNNER_TEMP, healing instead"
    heal || echo "::warning::Healing the keychain state failed"
  fi
  for path in "$TEMP_DIR"/le-job-*.keychain-db; do
    [ -e "$path" ] || continue
    "$SECURITY" delete-keychain "$path" || echo "::warning::Could not delete $(basename "$path")"
    rm -f "$path"
  done
  rm -f "$BACKUP_DEFAULT" "$BACKUP_LIST"
  default=$(current_default)
  if [ "$default" != "$LOGIN" ]; then
    echo "::error::Default keychain is '$default' after restore, expected the login keychain (docs/reference/testflight.md, #839)"
    exit 1
  fi
  echo "Default keychain is the login keychain again"
}

case "${1:-}" in
  heal) heal ;;
  prepare) prepare ;;
  restore) restore ;;
  *) echo "usage: $0 heal|prepare|restore" >&2; exit 2 ;;
esac
