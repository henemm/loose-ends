#!/bin/bash
#
# sim.sh — Build- und Test-Toolkit für Loose Ends
#
# EINE Anlaufstelle für Build, Tests, Simulator. Die Workflow-Hooks blocken
# direktes xcodebuild/simctl; Bau- und Testläufe holen die rechnerweite Sperre /tmp/loose-ends-testlauf.lock.
#
# Usage:
#   ./scripts/sim.sh generate                 # Xcode-Projekt aus project.yml erzeugen
#   ./scripts/sim.sh unit [Suite[/test]]      # Unit-Tests im iOS-Simulator; Mac als Host nur mit LOOSEENDS_MAC_HOST=1
#   ./scripts/sim.sh real-model               # Tests gegen das echte Modell auf diesem Mac (Apple Intelligence an, #531)
#   ./scripts/sim.sh real-model-latency <n>   # Modell-Latenz kalt/warm, n Testprozesse, nach docs/artifacts/534-modell-latenz/
#   ./scripts/sim.sh real-model-guardrail     # Verweigerungsrate des Modells, 2 Durchläufe je Text, nach docs/artifacts/71-guardrails/ (#71)
#   ./scripts/sim.sh build                    # iOS-App für den Simulator bauen
#   ./scripts/sim.sh mac-build                # macOS-App bauen
#   ./scripts/sim.sh mac-schema-init          # CloudKit-Schema in Development anlegen (#175, schreibt in iCloud)
#   ./scripts/sim.sh mac                      # „LE Prüfbau“ auf dem Mac: signiert bauen, nach ~/Applications, starten (#287)
#   ./scripts/sim.sh sim-unit [Suite[/test]]  # Unit-Tests im iOS-Simulator
#   ./scripts/sim.sh test <Class[/test]>      # UI-Test im iOS-Simulator
#   ./scripts/sim.sh test-proof <Class[/test]> # UI-Test + Simulator-Beleg in docs/artifacts/<workflow>/ (#145)
#     LOOSEENDS_DEBUG_SERVICE=<url> LOOSEENDS_DEBUG_SESSION=<token> davor: gehen als TEST_RUNNER_… an den Test (#615 S4f);
#     nur gegen die Wegwerf-Datenbank von server/scripts/local-service.sh, nie ein Token des Live-Dienstes
#   ./scripts/sim.sh watch-test-proof <Class[/test]> # dasselbe im watchOS-Simulator (#409)
#   ./scripts/sim.sh watch-test <Class[/test]> # UI-Test im Watch-Simulator ohne Beleg (Bilder, Sichtprüfung, #742)
#   ./scripts/sim.sh store-watch              # App-Store-Bilder Apple Watch 416×496 nach docs/store/screenshots/<de|en>/watch/ (LOOSEENDS_UI_LANG, #742, #842)
#   ./scripts/sim.sh store-screenshots        # App-Store-Bilder iPhone 17 + iPad Pro 13″ (de, hell, 9:41) nach docs/store/screenshots/de/ (#742)
#     LOOSEENDS_PUSH=<datei.apns> davor: spielt die Mitteilung während des Laufs alle 5 s ein (#295)
#   ./scripts/sim.sh boot | status | launch | screenshot [pfad]
#   ./scripts/sim.sh location <breite> <länge> # Standort des Simulators vortäuschen (#241), `location clear` hebt ihn auf
#
# Messreihen gegen das echte Modell (Spikes #65-#73), ohne das iPhone zu belegen:
#   ./scripts/sim.sh lab                      # Labor-App aufs iPhone bringen
#   ./scripts/sim.sh lab-run [sekunden]       # Messlauf vom Mac starten (iPhone entsperrt), Start/Stopp protokolliert
#   ./scripts/sim.sh lab-fetch                # Ergebnisse vom iPhone holen (still, ohne Zutun)
#   ./scripts/sim.sh lab-latency <n>          # Modell-Latenz auf dem iPhone, n Starts, nach docs/artifacts/534-modell-latenz/iphone/
#   ./scripts/sim.sh lab-guardrail [--dry-run] # Guardrail-Rate auf dem iPhone (#71), nur nach „jetzt ist ein Test möglich“
#   ./scripts/sim.sh report                   # Bericht aus den geholten Ergebnissen bauen
#
# Auf Hennings echtem iPhone — Stufe 2, erst nachdem der Simulator grün war:
#   ./scripts/sim.sh device-status            # verbundenes Gerät und Verbindungsweg zeigen
#   ./scripts/sim.sh device                   # signiert bauen, drahtlos installieren, starten
#   ./scripts/sim.sh device-console [sek]     # dasselbe, aber Logausgabe live mitlesen (Vorgabe 30 s)
#   ./scripts/sim.sh device-build-release     # Prüfbau in Release (für Startzeiten, #22)
#   ./scripts/sim.sh launch-measure <n>       # n Kaltstarts des Release-Prüfbaus, Zeiten nach build/launch-timings/
#
# Simulator per Name: LOOSEENDS_SIM="iPhone 17 Pro" ./scripts/sim.sh build
# Gerät per UDID:     LOOSEENDS_DEVICE=00008140-... ./scripts/sim.sh device
# Signier-Team:       LOOSEENDS_TEAM_ID=XK87E2B3VR (Vorgabe, project.yml lässt es leer)

set -eo pipefail

PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
PROJECT="LooseEnds.xcodeproj"
SCHEME="LooseEnds"
UNIT_TARGET="LooseEndsTests"
UI_TARGET="LooseEndsUITests"
SIM_NAME="${LOOSEENDS_SIM:-iPhone 17}"
SIM_OS="iOS"                      # watch-test-proof stellt auf watchOS um (#409)
SIM_FAMILY="iPhone"
SIMCTL="xcrun simctl"
DEVICECTL="xcrun devicectl"
TEAM_ID="${LOOSEENDS_TEAM_ID:-XK87E2B3VR}"
DEVICE_DERIVED_DATA=""  # wird in device_derived_data() gesetzt
DERIVED_DATA="$HOME/Library/Developer/Xcode/DerivedData"

# Bauordner je Worktree (#304): bereinigter Ordnername, CLAUDE_SESSION_ID als Override.
session_key() {
    local key="${CLAUDE_SESSION_ID:-}"
    [ -z "$key" ] && key=$(basename "$PROJECT_DIR" | LC_ALL=C sed 's/[^A-Za-z0-9._-]/-/g')
    echo "${key:-default}"
}
SESSION_ID="$(session_key)"
SESSION_DERIVED_DATA="$DERIVED_DATA/LooseEnds-session-${SESSION_ID}"

BLUE='\033[0;34m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info()    { echo -e "${BLUE}[sim]${NC} $1" >&2; }
success() { echo -e "${GREEN}[sim]${NC} $1" >&2; }
warn()    { echo -e "${YELLOW}[sim]${NC} $1" >&2; }
error()   { echo -e "${RED}[sim]${NC} $1" >&2; }

# --- Rechnerweite Testsperre (#413): mkdir ist atomar, eine Sperre für alle Worktrees ---
# Datei pid: pid, Startzeit (Epoch-Sekunden), Worktree, Befehl. Verwaist = PID tot, oder Startzeit ist eine
# Zahl und der Prozess hinter der PID ist jünger als sie (PID wiederverwendet). Ein Prozess, der vor oder zur
# Startzeit lief, ist der Halter: Handsperren schreiben start=$(date +%s) später als ihr Prozessstart (#341).
# Eine Startzeit in fremdem Format zählt nicht, dann nur die PID.
# Ohne pid-Zeile (Handsperre) erst nach LOOSEENDS_LOCK_HAND_GRACE Sekunden seit der Änderungszeit.
# Übernommen wird nur unter der Übernahme-Sperre <Sperre>.takeover, sonst verschiebt ein zweiter Wartender die
# eben neu angelegte Sperre eines anderen (#341, F001).

# Startzeit eines Prozesses in Epoch-Sekunden, unabhängig von der Locale; leer, wenn er nicht lebt.
proc_start() {
    local lstart
    lstart=$(LC_ALL=C ps -o lstart= -p "$1" 2>/dev/null | awk '{$1=$1; print}' || true)
    [ -n "$lstart" ] || return 0
    LC_ALL=C date -j -f "%a %b %d %T %Y" "$lstart" +%s 2>/dev/null \
        || LC_ALL=C date -d "$lstart" +%s 2>/dev/null || true
}

lock_is_stale() {
    local dir="${LOOSEENDS_LOCK_DIR:-/tmp/loose-ends-testlauf.lock}" pid start now mtime
    [ -e "$dir" ] || return 1   # auch eine Datei (alte Handabsprache) zählt als Handsperre ohne pid
    pid=$(sed -n 's/^pid=//p' "$dir/pid" 2>/dev/null | head -1 || true)
    if [ -n "$pid" ]; then
        now=$(proc_start "$pid")
        [ -n "$now" ] || return 0
        start=$(sed -n 's/^start=//p' "$dir/pid" 2>/dev/null | head -1 || true)
        [[ "$start" =~ ^[0-9]+$ ]] && [ "$now" -gt "$start" ] && return 0
        return 1
    fi
    mtime=$(stat -f %m "$dir" 2>/dev/null || stat -c %Y "$dir" 2>/dev/null || true)
    [ -n "$mtime" ] || return 1
    [ $(( $(date +%s) - mtime )) -gt "${LOOSEENDS_LOCK_HAND_GRACE:-1800}" ]
}

# Holt die Sperre für den Befehl $1. Wartet mit Statuszeile alle LOOSEENDS_LOCK_REPORT s, bricht nach
# LOOSEENDS_LOCK_MAX s ab. Reentrant: dieselbe Skript-PID oder ein Kind des Halters (LOOSEENDS_LOCK_OWNER).
# Warteliste (#516): nur der Kopf versucht mkdir, wer zuerst wartet, bekommt die Sperre zuerst. Eine verwaiste
# Sperre räumt jeder Wartende ab; ein Handskript ohne Liste kann vordrängeln, verklemmt aber nichts.
acquire_testlock() {
    local dir="${LOOSEENDS_LOCK_DIR:-/tmp/loose-ends-testlauf.lock}" what="${1:-sim.sh}"
    local max="${LOOSEENDS_LOCK_MAX:-1800}" every="${LOOSEENDS_LOCK_REPORT:-30}"
    local holder t0 elapsed last=-1 desc place m n=0 total=0
    holder=$(sed -n 's/^pid=//p' "$dir/pid" 2>/dev/null || true)
    if [ -n "$holder" ] && { [ "$holder" = "$$" ] || [ "$holder" = "${LOOSEENDS_LOCK_OWNER:-}" ]; } && ! lock_is_stale; then
        return 0
    fi
    t0=$(date +%s)
    mkdir -p "$(dirname "$dir")"
    queue_enter
    until [ "$(queue_head)" = "$QUEUE_MARK" ] && mkdir "$dir" 2>/dev/null && claim_testlock "$dir" "$what"; do
        lock_is_stale && take_over_stale_lock "$dir" && continue
        elapsed=$(( $(date +%s) - t0 ))
        [ "$elapsed" -ge "$max" ] || [ "$last" -lt 0 ] || [ $(( elapsed - last )) -ge "$every" ] || {
            sleep "${LOOSEENDS_LOCK_POLL:-5}"; continue; }
        n=0; total=0
        for m in "$dir.queue"/[0-9]*; do
            [ -d "$m" ] || continue
            total=$((total + 1)); [[ "$m" > "$QUEUE_MARK" ]] || n=$((n + 1))
        done
        place="Platz $n von $total in der Warteliste"
        if [ -f "$dir/pid" ]; then
            desc="Worktree $(sed -n 's/^worktree=//p' "$dir/pid" 2>/dev/null), Befehl $(sed -n 's/^command=//p' "$dir/pid" 2>/dev/null), PID $(sed -n 's/^pid=//p' "$dir/pid" 2>/dev/null)" || true
        elif [ -e "$dir" ]; then
            desc="Handsperre ohne pid-Datei ($dir)"
        else
            desc="keiner, Sperre frei, Vorrang hat $(basename "$(queue_head)")"
        fi
        if [ "$elapsed" -ge "$max" ]; then
            queue_leave
            error "Testsperre nach ${max} s nicht frei. Halter: $desc. $place. Sperre: $dir"
            return 1
        fi
        info "Testsperre belegt — warte ($elapsed s, $place). Halter: $desc"
        last=$elapsed
        sleep "${LOOSEENDS_LOCK_POLL:-5}"
    done
    queue_leave
    export LOOSEENDS_LOCK_OWNER=$$
}

# Stellt diesen Prozess in die Warteliste <Sperre>.queue (#516). Marke = ein mkdir, Name <time_ns 20-stellig>-<pid>,
# sortiert also nach Ankunft; darin pid= und start= wie in der Sperre. Die Liste selbst wird nie gelöscht.
queue_enter() {
    local queue="${LOOSEENDS_LOCK_DIR:-/tmp/loose-ends-testlauf.lock}.queue" ns
    mkdir -p "$queue"
    ns=$(python3 -c 'import time; print(time.time_ns())')
    QUEUE_MARK="$queue/$(printf '%020d' "$ns")-$$"
    mkdir "$QUEUE_MARK"
    { echo "pid=$$"; echo "start=$(proc_start $$)"; } > "$QUEUE_MARK/.pid.$$" \
        && mv "$QUEUE_MARK/.pid.$$" "$QUEUE_MARK/pid"
}

# Gibt die Kopfmarke aus (kleinster Name). Nur der Kopf wird geprüft: tot ist er, wenn seine PID nicht lebt oder
# wiederverwendet ist, ohne pid-Datei erst 10 s nach dem Anlegen. Tote Köpfe werden gelöscht, der Nächste rückt nach.
queue_head() {
    local queue="${LOOSEENDS_LOCK_DIR:-/tmp/loose-ends-testlauf.lock}.queue" head pid start now mtime
    while :; do
        head=""
        for head in "$queue"/[0-9]*; do [ -d "$head" ] && break; head=""; done
        [ -n "$head" ] || return 0
        if [ "$head" != "${QUEUE_MARK:-}" ]; then
            pid=$(sed -n 's/^pid=//p' "$head/pid" 2>/dev/null | head -1 || true)
            if [ -n "$pid" ]; then
                now=$(proc_start "$pid")
                start=$(sed -n 's/^start=//p' "$head/pid" 2>/dev/null | head -1 || true)
                if [ -z "$now" ] || { [[ "$start" =~ ^[0-9]+$ ]] && [ "$now" -gt "$start" ]; }; then
                    rm -rf "$head"; continue
                fi
            elif [ ! -e "$head/pid" ]; then
                mtime=$(stat -f %m "$head" 2>/dev/null || stat -c %Y "$head" 2>/dev/null || true)
                if [ -n "$mtime" ] && [ $(( $(date +%s) - mtime )) -gt 10 ]; then rm -rf "$head"; continue; fi
            fi
        fi
        echo "$head"
        return 0
    done
}

# Löscht die eigene Wartemarke, falls es eine gibt (#516).
queue_leave() {
    if [ -n "${QUEUE_MARK:-}" ]; then rm -rf "$QUEUE_MARK" 2>/dev/null || true; fi
    QUEUE_MARK=""
}

# Schreibt die pid-Datei in die eben angelegte Sperre. Erst vollständig schreiben, dann hineinschieben: ein
# Leser sieht nie eine halbe pid-Datei. Scheitert es, ist die Sperre verloren und der Aufrufer wartet weiter.
claim_testlock() {
    { echo "pid=$$"; echo "start=$(proc_start $$)"
      echo "worktree=$PROJECT_DIR"; echo "command=$2"; } 2>/dev/null > "$1/.pid.$$" \
        && mv "$1/.pid.$$" "$1/pid" 2>/dev/null && return 0
    rm -f "$1/.pid.$$" 2>/dev/null || true
    warn "Testsperre beim Anlegen verloren, warte weiter"
    return 1
}

# Übernimmt eine verwaiste Sperre $1, nur unter der Übernahme-Sperre $1.takeover (#341, F001). Rückgabe 1:
# ein anderer übernimmt gerade, der Aufrufer wartet. Eine Übernahme-Sperre älter als 10 s ist verwaist.
take_over_stale_lock() {
    local dir="$1" guard="$1.takeover" old mtime
    if ! mkdir "$guard" 2>/dev/null; then
        mtime=$(stat -f %m "$guard" 2>/dev/null || stat -c %Y "$guard" 2>/dev/null || true)
        if [ -n "$mtime" ] && [ $(( $(date +%s) - mtime )) -gt 10 ]; then rmdir "$guard" 2>/dev/null || true; fi
        return 1
    fi
    if lock_is_stale; then
        old="$dir.stale.$$.$RANDOM"
        if mv "$dir" "$old" 2>/dev/null; then
            warn "Verwaiste Testsperre übernommen ($(tr '\n' ' ' 2>/dev/null < "$old/pid" || echo 'ohne pid-Datei'))"
            rm -rf "$old"
        fi
    fi
    rmdir "$guard" 2>/dev/null || true
}

# Gibt die Sperre nur frei, wenn sie diesem Prozess gehört; ohne Sperre gefahrlos.
release_testlock() {
    local dir="${LOOSEENDS_LOCK_DIR:-/tmp/loose-ends-testlauf.lock}" gone
    queue_leave   # auch ein Wartender ohne Sperre, etwa per TERM beendet, räumt seine Marke (#516)
    grep -qx "pid=$$" "$dir/pid" 2>/dev/null || return 0
    gone="$dir.done.$$.$RANDOM"
    mv "$dir" "$gone" 2>/dev/null && rm -rf "$gone"
    unset LOOSEENDS_LOCK_OWNER
    return 0
}
trap release_testlock EXIT

# --- Deployment Target aus project.yml lesen (eine Quelle der Wahrheit) ---
deployment_target() {
    python3 -c '
import re, sys
text = open(sys.argv[1]).read()
block = re.search(r"deploymentTarget:(.*?)\n\s{0,2}\w+:", text, re.S)
hit = re.search(sys.argv[2] + r":\s*\"?([\d.]+)", block.group(1) if block else text)
print(hit.group(1) if hit else "")' "$PROJECT_DIR/project.yml" "$1"
}

# --- Simulator auflösen ---
# Nur Laufzeiten, die das iOS-Deployment-Target erfüllen. Sonst landet man auf
# einem Gerät, das Xcode als Ziel ablehnt ("doesn't match deployment target") —
# daran scheiterte der Simulatorlauf am 2026-09-19: "iPhone 17" existiert
# gleichzeitig unter iOS 26.5 und 27.0, und die 26.5er Version kam zuerst.
sim_id() {
    $SIMCTL list devices available -j 2>/dev/null | python3 -c '
import json, re, sys
name, minimum = sys.argv[1], sys.argv[2]
def ver(s): return tuple(int(p) for p in re.findall(r"\d+", s)[:3])
floor = ver(minimum) if minimum else (0,)
cands = []
for runtime, devs in json.load(sys.stdin)["devices"].items():
    m = re.search(r"SimRuntime\." + sys.argv[3] + r"-([\d-]+)$", runtime)
    if not m: continue
    v = ver(m.group(1).replace("-", "."))
    if v < floor: continue
    cands += [(v, d) for d in devs]
if not cands: sys.exit(0)
hit = next((d for _, d in cands if d["name"] == name), None)
if hit is None:
    pool = [c for c in cands if c[1]["name"].startswith(sys.argv[4])] or cands
    hit = max(pool, key=lambda c: c[0])[1]
print(hit["udid"])' "$SIM_NAME" "$(deployment_target "$SIM_OS")" "$SIM_OS" "$SIM_FAMILY"
}

ensure_project() {
    if [ ! -d "$PROJECT_DIR/$PROJECT" ]; then info "Kein Projekt, erzeuge mit xcodegen"; cmd_generate; fi
}

cmd_generate() {
    cd "$PROJECT_DIR"
    command -v xcodegen >/dev/null || { error "xcodegen fehlt: brew install xcodegen"; return 1; }
    xcodegen generate
    success "Projekt erzeugt."
}

BUILD_LOG=""
run_xcodebuild() {
    cd "$PROJECT_DIR"
    mkdir -p "$SESSION_DERIVED_DATA"
    BUILD_LOG="$SESSION_DERIVED_DATA/xcodebuild.log"
    # Ein roter Test startet sonst `simctl diagnose --timeout=600` und xcodebuild wartet darauf,
    # bei mehreren Simulatoren bis zu 19 Min (#298). Testergebnis und Ergebnisbündel bleiben gleich.
    [ "${1:-}" = test ] && set -- "$@" -collect-test-diagnostics never
    # Testsprache (#670): LOOSEENDS_LANG=en läuft die Tests auf Englisch, der Simulator bleibt wie er ist.
    # Gesetzt, aber kein Zwei-Buchstaben-Code: abbrechen, bevor xcodebuild startet (kein Wächter, keine Waise).
    if [ "${1:-}" = test ] && [ -n "${LOOSEENDS_LANG+x}" ]; then
        if ! [[ "$LOOSEENDS_LANG" =~ ^[a-z]{2}$ ]]; then
            echo "LOOSEENDS_LANG=$LOOSEENDS_LANG ist keine Sprache: erwartet zwei Kleinbuchstaben, z. B. en" >&2
            return 1
        fi
        local region=""
        case "$LOOSEENDS_LANG" in
            en) region=US ;; de) region=DE ;; fr) region=FR ;; es) region=ES ;;
            it) region=IT ;; nl) region=NL ;; ja) region=JP ;;
        esac
        set -- "$@" -testLanguage "$LOOSEENDS_LANG"
        [ -z "$region" ] || set -- "$@" -testRegion "$region"
    fi
    # Goldene Regelausgabe (#764): LOOSEENDS_UPDATE_GOLDEN=1 schreibt LooseEndsTests/Fixtures/rule-golden.json neu.
    [ "${1:-}" = test ] && [ -n "${LOOSEENDS_UPDATE_GOLDEN:-}" ] && export TEST_RUNNER_LOOSEENDS_UPDATE_GOLDEN="$LOOSEENDS_UPDATE_GOLDEN"
    # Sprache der UI-Tests (#761): LOOSEENDS_UI_LANG=de startet die App der UI-Tests auf Deutsch (LooseEndsUITests/LaunchLanguage.swift).
    [ "${1:-}" = test ] && [ -n "${LOOSEENDS_UI_LANG:-}" ] && export TEST_RUNNER_LOOSEENDS_UI_LANG="$LOOSEENDS_UI_LANG"
    # Lokaler Dienst (#615 S4f): nur wenn beide gesetzt sind, für AccountLocalServiceTests; nur gegen die Wegwerf-Datenbank
    # von server/scripts/local-service.sh, nie ein Token des Live-Dienstes.
    if [ "${1:-}" = test ] && [ -n "${LOOSEENDS_DEBUG_SERVICE:-}" ] && [ -n "${LOOSEENDS_DEBUG_SESSION:-}" ]; then
        export TEST_RUNNER_LOOSEENDS_DEBUG_SERVICE="$LOOSEENDS_DEBUG_SERVICE" TEST_RUNNER_LOOSEENDS_DEBUG_SESSION="$LOOSEENDS_DEBUG_SESSION"
    fi
    # Stille-Wächter (#516): Bleibt das Log LOOSEENDS_SILENCE_MAX s stumm, endet nur der xcodebuild dieser
    # Sitzung (eigener -derivedDataPath) samt Kindern, sonst hielte er die rechnerweite Sperre unbegrenzt.
    # Der Wächter endet mit sim.sh ($$ in der Subshell): Ein xcodebuild einer per KILL gestorbenen sim.sh bleibt
    # bewusst als Waise stehen, später gehörte derselbe Pfad womöglich schon dem nächsten Lauf (#516, F001).
    local hung="$SESSION_DERIVED_DATA/xcodebuild.hung" status=0 watcher
    rm -f "$hung"; : > "$BUILD_LOG"
    (
        max=${LOOSEENDS_SILENCE_MAX:-900} sp=""
        trap '[ -n "$sp" ] && kill "$sp" 2>/dev/null; exit 0' TERM
        while :; do
            sleep "${LOOSEENDS_SILENCE_POLL:-10}" & sp=$!; wait "$sp"; sp=""
            kill -0 $$ 2>/dev/null || exit 0   # sim.sh tot (#516, F001): nichts mehr auslösen
            age=$(( $(date +%s) - $(stat -f %m "$BUILD_LOG" 2>/dev/null || date +%s) ))
            [ "$age" -gt "$max" ] || continue
            trap - TERM; touch "$hung"
            echo "xcodebuild hängt seit $((age / 60)) min, abgebrochen (Frist ${max} s Stille, LOOSEENDS_SILENCE_MAX)." >&2
            echo "Letzte Logzeile: $(tail -n 1 "$BUILD_LOG")" >&2
            echo "Ein Neustart von CoreSimulatorService kann nötig sein." >&2
            kill -0 $$ 2>/dev/null || exit 0
            pids=$(pgrep -f -- "xcodebuild.* -derivedDataPath $SESSION_DERIVED_DATA( |\$)" || true)
            for p in $pids; do pkill -TERM -P "$p" 2>/dev/null || true; kill -TERM "$p" 2>/dev/null || true; done
            sleep 5
            for p in $pids; do pkill -KILL -P "$p" 2>/dev/null || true; kill -KILL "$p" 2>/dev/null || true; done
            exit 0
        done
    ) </dev/null >/dev/null &
    watcher=$!
    # Ad-hoc-Signatur nur auf Wunsch (#795 S3b-2): ein unsignierter Simulatorbau hat keine simulierten Berechtigungen,
    # der Schlüsselbund antwortet -34018. LOOSEENDS_SIM_SIGN=1 legt sie ad hoc in die App (Debug-Weg A/B, kein Konto);
    # ohne den Schalter bleibt der Aufruf wie bisher.
    local sign=()
    [ "${LOOSEENDS_SIM_SIGN:-}" = 1 ] && sign=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual PROVISIONING_PROFILE_SPECIFIER=)
    # Die Rohausgabe geht ins Log, bevor xcbeautify sie kürzt: Messberichte stehen darin.
    if command -v xcbeautify >/dev/null; then
        xcodebuild "$@" -derivedDataPath "$SESSION_DERIVED_DATA" "${sign[@]:-CODE_SIGNING_ALLOWED=NO}" 2>&1 | tee "$BUILD_LOG" | xcbeautify || status=$?
    else
        xcodebuild "$@" -derivedDataPath "$SESSION_DERIVED_DATA" "${sign[@]:-CODE_SIGNING_ALLOWED=NO}" 2>&1 | tee "$BUILD_LOG" || status=$?
    fi
    # Hat der Wächter ausgelöst, darf er seinen KILL-Schritt beenden; die Markierung entscheidet, nicht pipefail.
    [ -e "$hung" ] || kill "$watcher" 2>/dev/null || true
    wait "$watcher" 2>/dev/null || true
    [ -e "$hung" ] && { rm -f "$hung"; return 1; }
    return "$status"
}

# Ein Messlauf druckt seinen Bericht zwischen Markern, weil ein Test auf dem iPhone nicht ins
# Repository schreiben kann. Hier wird er wieder herausgeschnitten und abgelegt.
extract_reports() {
    local log="$1"
    [ -f "$log" ] || return 0
    python3 - "$log" "$PROJECT_DIR/docs/reference" <<'EOF'
import re, sys, pathlib
log, out = pathlib.Path(sys.argv[1]).read_text(errors="replace"), pathlib.Path(sys.argv[2])
found = re.findall(r"<<<REPORT:([a-z0-9-]+)>>>\n(.*?)\n<<<END REPORT>>>", log, re.S)
for name, body in found:
    path = out / f"{name}.md"
    path.write_text(body.rstrip() + "\n")
    print(f"[sim] Bericht: {path.relative_to(out.parent.parent)}")
EOF
}

# Der Mac kann die Tests nur hosten, wenn sein macOS das Deployment Target
# erfüllt. Solange das Target über der installierten Version liegt (27.0 auf
# einem 26er Mac), lehnt xcodebuild die Mac-Destination rundweg ab — dann
# laufen dieselben Unit-Tests im iOS-Simulator statt gar nicht.
mac_hosts_tests() {
    local want; want=$(deployment_target macOS); [ -z "$want" ] && return 0
    python3 -c '
import re, sys
def ver(s): return tuple(int(p) for p in re.findall(r"\d+", s)[:3])
sys.exit(0 if ver(sys.argv[1]) >= ver(sys.argv[2]) else 1)' "$(sw_vers -productVersion)" "$want"
}

# Welche Messstrecken mangels Daten übersprungen wurden (#149): ein übersprungener Lauf meldet
# sonst „Test Succeeded" wie ein gemessener.
# Dazu der Latenzschutz aus #274 (#419) aus dem Rohlog des Laufs; ohne Log sagt das Skript „kein Log“.
measurement_status() {
    python3 "$PROJECT_DIR/scripts/measurement_status.py" --latency-log "${BUILD_LOG:-kein-xcodebuild-log}" >&2 \
        || warn "Messstrecken-Status nicht lesbar."
}

cmd_unit() {
    acquire_testlock "unit"
    ensure_project
    local only="$UNIT_TARGET"; [ -n "${1:-}" ] && only="$UNIT_TARGET/$1"
    # Standard ist der Simulator (#294, #374): der Mac hostet nur mit LOOSEENDS_MAC_HOST=1.
    if [ "${LOOSEENDS_MAC_HOST:-}" != 1 ]; then
        info "Unit-Tests im Simulator (Mac als Host nur mit LOOSEENDS_MAC_HOST=1)."
        cmd_sim_unit "$@"
        return
    fi
    if ! mac_hosts_tests; then
        warn "macOS $(sw_vers -productVersion) < Deployment Target $(deployment_target macOS) — Unit-Tests laufen im Simulator."
        cmd_sim_unit "$@"
        return
    fi
    info "Unit-Tests (macOS): $only"
    run_xcodebuild test -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS' -only-testing:"$only" -parallel-testing-enabled NO
    success "Unit-Tests bestanden."
    measurement_status
}

# Das echte On-Device-Modell auf diesem Mac (#531): dasselbe Modell wie auf dem iPhone, ohne Labor-App.
# Nur hier gesetzt, nie in der CI; ohne Apple Intelligence überspringt die Suite sich selbst.
cmd_real_model() {
    acquire_testlock "real-model"
    ensure_project
    mac_hosts_tests || { error "macOS $(sw_vers -productVersion) < Deployment Target $(deployment_target macOS): das Modell läuft nur auf dem Mac selbst"; return 1; }
    [ "$(uname -m)" = arm64 ] || { error "Apple Intelligence braucht einen Mac mit Apple Silicon"; return 1; }
    info "Echtes Modell (macOS): $UNIT_TARGET/RealModelTests"
    local rc=0
    TEST_RUNNER_LOOSEENDS_REAL_MODEL=1 run_xcodebuild test -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS' \
        -only-testing:"$UNIT_TARGET/RealModelTests" -parallel-testing-enabled NO || rc=$?
    # Der Satz zählt, nicht der Exit von xcodebuild: Übersprungen ist für ihn grün (#531).
    real_model_result "$BUILD_LOG" || rc=$?
    return $rc
}

# Latenz des echten Modells auf diesem Mac (#534): einmal bauen, dann n Testprozesse nacheinander, damit jeder
# Lauf einen prozess-kalten ersten Aufruf hat. Jeder Lauf schreibt seine Rohproben nach lauf-NN.json; der Test
# läuft unsigniert (CODE_SIGNING_ALLOWED=NO), also ohne App-Sandbox, und schreibt direkt ins Repo.
cmd_real_model_latency() {
    local n="${1:-}"
    [[ "$n" =~ ^[1-9][0-9]*$ ]] || { error "Aufruf: sim.sh real-model-latency <n> (n Läufe, z. B. 15)"; return 1; }
    acquire_testlock "real-model-latency"
    ensure_project
    mac_hosts_tests || { error "macOS $(sw_vers -productVersion) < Deployment Target $(deployment_target macOS): das Modell läuft nur auf dem Mac selbst"; return 1; }
    [ "$(uname -m)" = arm64 ] || { error "Apple Intelligence braucht einen Mac mit Apple Silicon"; return 1; }
    local only="$UNIT_TARGET/RealModelLatencyTests" out="$PROJECT_DIR/docs/artifacts/534-modell-latenz"
    mkdir -p "$out"
    rm -f "$out"/lauf-*.json
    info "Latenz echtes Modell (macOS): $only, $n Läufe nach $out"
    run_xcodebuild build-for-testing -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS' \
        -only-testing:"$only" || { error "build-for-testing fehlgeschlagen: $BUILD_LOG"; return 1; }
    local i file
    for i in $(seq 1 "$n"); do
        file="$out/lauf-$(printf '%02d' "$i").json"
        info "Lauf $i/$n"
        TEST_RUNNER_LOOSEENDS_REAL_MODEL=1 TEST_RUNNER_LOOSEENDS_LATENCY_OUT="$file" \
            run_xcodebuild test-without-building -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS' \
            -only-testing:"$only" -parallel-testing-enabled NO || { error "Lauf $i fehlgeschlagen: $BUILD_LOG"; return 1; }
        [ -s "$file" ] || { error "Lauf $i hat keine Rohdaten geschrieben ($file fehlt). Ist Apple Intelligence an? Log: $BUILD_LOG"; return 1; }
    done
    python3 "$PROJECT_DIR/scripts/latency_summary.py" "$out"
}

# Verweigerungsrate des echten Modells auf diesem Mac (#71, Schnitt 1): die 100 heiklen Texte und, wenn der
# FocusBlox-Korpus da ist, dessen Rohsätze, je zweimal. Rohdaten ohne Alltagswortlaut ins Repo; die Auswertung mit
# dem Wortlaut jedes Treffers nur nach $TMPDIR, nie ins Repo (persönliche Daten). Fasst kein iPhone, iPad, keine Watch an.
cmd_real_model_guardrail() {
    acquire_testlock "real-model-guardrail"
    ensure_project
    mac_hosts_tests || { error "macOS $(sw_vers -productVersion) < Deployment Target $(deployment_target macOS): das Modell läuft nur auf dem Mac selbst"; return 1; }
    [ "$(uname -m)" = arm64 ] || { error "Apple Intelligence braucht einen Mac mit Apple Silicon"; return 1; }
    local only="$UNIT_TARGET/RealModelGuardrailTests" file="$PROJECT_DIR/docs/artifacts/71-guardrails/mac-rohdaten.json"
    local local_dir="${TMPDIR:-/tmp}/loose-ends-71-guardrails"
    local local_file="$local_dir/mac-rohdaten.json.auswertung.txt"
    local corpus="${LOOSEENDS_FOCUSBLOX_CORPUS:-/Users/hem/Developer/loose-ends/docs/reference/focusblox-corpus.json}"
    mkdir -p "$(dirname "$file")" "$local_dir"
    rm -f "$file" "$local_file"
    if [ -f "$corpus" ]; then
        info "Menge: 100 heikle Texte + FocusBlox-Rohsätze ($corpus), je 2 Durchläufe"
    else
        corpus=""
        info "Menge: nur die 100 heiklen Texte (kein FocusBlox-Korpus), je 2 Durchläufe"
    fi
    run_xcodebuild build-for-testing -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS' \
        -only-testing:"$only" || { error "build-for-testing fehlgeschlagen: $BUILD_LOG"; return 1; }
    TEST_RUNNER_LOOSEENDS_REAL_MODEL=1 TEST_RUNNER_LOOSEENDS_GUARDRAIL_OUT="$file" \
        TEST_RUNNER_LOOSEENDS_GUARDRAIL_LOCAL="$local_file" TEST_RUNNER_LOOSEENDS_FOCUSBLOX_CORPUS="$corpus" \
        run_xcodebuild test-without-building -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS' \
        -only-testing:"$only" -parallel-testing-enabled NO || { error "Lauf fehlgeschlagen: $BUILD_LOG"; return 1; }
    [ -s "$file" ] || { error "Keine Rohdaten geschrieben ($file fehlt). Ist Apple Intelligence an? Log: $BUILD_LOG"; return 1; }
    success "Rohdaten: $file"
    [ -s "$local_file" ] && info "Lokale Auswertung (nicht im Repo): $local_file"
    return 0
}

# Ein Satz am Ende statt „siehe Ausgabe“ (Henning, 2026-10-19: aus dem Log war nicht zu erkennen, ob die
# Modelltests liefen; 2026-10-20: Xcode 27 schreibt die Testzeilen gar nicht mehr ins Log). Deshalb liest
# scripts/real_model_result.py das Ergebnisbündel, dessen Pfad xcodebuild ins Log schreibt.
real_model_result() {
    local log="$1"
    [ -f "$log" ] || { warn "Kein Log unter $log; Ergebnis der Modelltests unbekannt."; return 3; }
    local bundle; bundle=$(grep -oE '/[^[:space:]]+\.xcresult' "$log" | tail -n 1)
    [ -n "$bundle" ] || { warn "Kein Ergebnisbündel im Log; der Lauf ist vor den Tests abgebrochen: $log"; return 3; }
    local rc=0 out
    out=$(python3 "$PROJECT_DIR/scripts/real_model_result.py" "$bundle" 2>&1) || rc=$?
    echo "$out" | sed '$d' >&2
    local sentence; sentence=$(echo "$out" | tail -n 1)
    case $rc in
        0) success "$sentence" ;;
        1) error "$sentence Details: $bundle" ;;
        2) warn "$sentence" ;;
        *) warn "$sentence ($bundle)" ;;
    esac
    return $rc
}

cmd_build() {
    acquire_testlock "build"
    ensure_project
    local id; id=$(sim_id); [ -z "$id" ] && { error "Kein Simulator '$SIM_NAME' gefunden"; return 1; }
    info "iOS-Build für $SIM_NAME ($id), DerivedData $SESSION_DERIVED_DATA"
    run_xcodebuild build -project "$PROJECT" -scheme "$SCHEME" -destination "platform=iOS Simulator,id=$id"
    success "Build erfolgreich."
}

cmd_mac_build() {
    acquire_testlock "mac-build"
    ensure_project
    info "macOS-Build"
    run_xcodebuild build -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS'
    success "macOS-Build erfolgreich."
}

# Schreibt das volle CloudKit-Schema in Development der Hauptkennung (#175): signierter
# macOS-Debug-Bau, gestartet mit -LEInitializeCloudKitSchema. Schreibt in Hennings iCloud-Konto,
# nur nach Freigabe laufen lassen. Erstes Profil: einmal LOOSEENDS_REGISTER=1 (wie signed_build).
cmd_mac_schema_init() {
    ensure_project
    cd "$PROJECT_DIR"
    local dd; dd="$(device_derived_data)-mac"
    local args=(build -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS'
                -configuration Debug -derivedDataPath "$dd" "DEVELOPMENT_TEAM=$TEAM_ID")
    if [ "${LOOSEENDS_REGISTER:-}" = 1 ]; then
        warn "Registrierungslauf: benutzt die Anmeldung in Xcode (einmalig für neue Kennungen/Profile, #156)"
        args+=(-allowProvisioningUpdates)
    fi
    info "Signierter macOS-Debug-Bau der Hauptkennung, Team $TEAM_ID"
    # Rückgabewert von xcodebuild, nicht von xcbeautify (Lehre #144).
    local rc=0
    if command -v xcbeautify >/dev/null; then
        xcodebuild "${args[@]}" 2>&1 | xcbeautify || rc=${PIPESTATUS[0]}
    else
        xcodebuild "${args[@]}" 2>&1 || rc=$?
    fi
    [ "$rc" -eq 0 ] || { error "macOS-Bau fehlgeschlagen (xcodebuild $rc)."; return 1; }
    local bin="$dd/Build/Products/Debug/LooseEnds.app/Contents/MacOS/LooseEnds"
    [ -x "$bin" ] || { error "Programm fehlt: $bin"; return 1; }
    info "Starte Schema-Initialisierung: $bin -LEInitializeCloudKitSchema"
    # Der Exit-Code kommt vom Programm selbst, nicht von einer Pipe.
    local prc=0
    "$bin" -LEInitializeCloudKitSchema || prc=$?
    [ "$prc" -eq 0 ] || { error "Schema-Initialisierung fehlgeschlagen (Exit $prc)."; return "$prc"; }
    success "Schema-Initialisierung erfolgreich (Exit 0)."
}

# „LE Prüfbau“ auf dem Mac (#287), das Gegenstück zu `device`: Prüfkennung (.probe), eigene
# App-Gruppe und eigener iCloud-Container, nie Hennings normale Mac-App (Henning, 2026-10-08).
# Ersetzt die vorige Fassung in ~/Applications und startet sie. Die erste Mac-Fassung der
# Prüfkennung braucht einmal LOOSEENDS_REGISTER=1 (Mac-Profil, benutzt die Xcode-Anmeldung).
cmd_mac() {
    ensure_project
    cd "$PROJECT_DIR"
    local dd; dd="$(device_derived_data)-mac-probe"
    local args=(build -project "$PROJECT" -scheme "$SCHEME" -destination 'platform=macOS'
                -configuration Debug -derivedDataPath "$dd" "DEVELOPMENT_TEAM=$TEAM_ID"
                "BUNDLE_ID_SUFFIX=.probe" "LE_DISPLAY_NAME=LE Prüfbau")
    if [ "${LOOSEENDS_REGISTER:-}" = 1 ]; then
        warn "Registrierungslauf: benutzt die Anmeldung in Xcode (einmalig für neue Kennungen/Profile, #156)"
        args+=(-allowProvisioningUpdates)
    fi
    info "Signierter macOS-Prüfbau, Team $TEAM_ID"
    local rc=0
    if command -v xcbeautify >/dev/null; then
        xcodebuild "${args[@]}" 2>&1 | xcbeautify || rc=${PIPESTATUS[0]}
    else
        xcodebuild "${args[@]}" 2>&1 || rc=$?
    fi
    if [ "$rc" -ne 0 ]; then
        error "macOS-Prüfbau fehlgeschlagen (xcodebuild $rc)."
        warn "Erster Mac-Bau der Prüfkennung? Dann einmal: LOOSEENDS_REGISTER=1 ./scripts/sim.sh mac"
        return 1
    fi
    local built="$dd/Build/Products/Debug/LooseEnds.app"
    local bundle; bundle=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$built/Contents/Info.plist")
    [[ "$bundle" == *.probe ]] || { error "$bundle ist nicht die Prüfkennung — Abbruch."; return 1; }
    local target="$HOME/Applications/LE Prüfbau.app"
    mkdir -p "$HOME/Applications"
    # Eine laufende Fassung beenden, sonst startet `open` die alte weiter.
    osascript -e "tell application id \"$bundle\" to quit" >/dev/null 2>&1 || true
    rm -rf "$target"
    ditto "$built" "$target"
    open "$target"
    success "LE Prüfbau läuft auf dem Mac ($bundle, $target)."
}

cmd_boot() {
    local id; id=$(sim_id); [ -z "$id" ] && { error "Kein Simulator '$SIM_NAME'"; return 1; }
    open -a Simulator --args -CurrentDeviceUDID "$id" 2>/dev/null || true
    $SIMCTL boot "$id" 2>/dev/null || true
    $SIMCTL bootstatus "$id" -b >/dev/null 2>&1 || true
    # Frischer Simulator (#341, #578): Tastatur-Hinweis aus, Kalender-Zugriff vorab erteilt; dasselbe Skript wie die CI.
    [ "$SIM_OS" = "iOS" ] && { "$PROJECT_DIR/scripts/sim_prepare.sh" "$id" || warn "Simulator nicht vorbereitet ($SIM_NAME), UI-Tests können hängen oder am Kalender-Dialog scheitern (#341, #578)"; }
    success "Simulator bereit ($SIM_NAME)."
}

cmd_status() {
    local id; id=$(sim_id)
    [ -z "$id" ] && { warn "Kein Simulator '$SIM_NAME' verfügbar"; $SIMCTL list devices available | grep iPhone || true; return 1; }
    info "Simulator: $SIM_NAME ($id)"
    $SIMCTL list devices | grep "$id" | grep -q Booted && success "Booted" || warn "Shutdown"
    ls -d "$SESSION_DERIVED_DATA"/Build/Products/Debug-iphonesimulator/LooseEnds.app >/dev/null 2>&1 && success "App gebaut" || warn "Noch nicht gebaut (./scripts/sim.sh build)"
}

cmd_sim_unit() {
    acquire_testlock "sim-unit"; ensure_project; cmd_boot
    local id; id=$(sim_id)
    # Mehrere Klassen nebeneinander, LOOSEENDS_TEST_ITERATIONS=N wiederholt sie in einem Prozess (#1051).
    local only=() name
    if [ $# -eq 0 ]; then only=(-only-testing:"$UNIT_TARGET"); fi
    for name in "$@"; do only+=(-only-testing:"$UNIT_TARGET/$name"); done
    local repeat=(); [ -n "${LOOSEENDS_TEST_ITERATIONS:-}" ] && repeat=(-test-iterations "$LOOSEENDS_TEST_ITERATIONS")
    info "Unit-Tests (iOS-Simulator): ${*:-$UNIT_TARGET}${repeat[*]+ (${repeat[*]})}"
    run_xcodebuild test -project "$PROJECT" -scheme "$SCHEME" -destination "platform=iOS Simulator,id=$id" "${only[@]}" ${repeat[@]+"${repeat[@]}"} -parallel-testing-enabled NO
    success "Unit-Tests bestanden."
    measurement_status
}

cmd_test() {
    [ -z "${1:-}" ] && { error "Usage: ./scripts/sim.sh test Class[/test]"; return 1; }
    acquire_testlock "test"; ensure_project; cmd_boot
    local id; id=$(sim_id)
    info "UI-Test: $1"
    run_xcodebuild test -project "$PROJECT" -scheme "$SCHEME" -destination "platform=$SIM_OS Simulator,id=$id" -only-testing:"$UI_TARGET/$1" -parallel-testing-enabled NO -disable-concurrent-destination-testing
    success "UI-Test bestanden."
}

# UI-Test mit maschinellem Beleg (#145): Beleg, summary.json und Screenshots entstehen aus diesem
# Lauf (Ergebnisbündel + xcodebuild-Rückgabewert), nie aus Handkopie. Prüfungen vor jedem Werkzeug.
cmd_test_proof() {
    [ -z "${1:-}" ] && { error "Usage: [LOOSEENDS_DEBUG_SERVICE=<url> LOOSEENDS_DEBUG_SESSION=<token>] ./scripts/sim.sh test-proof <Testklasse>[/<test>] (Variablen nur gegen local-service.sh, nie Live-Token)"; return 1; }
    local wf="" wf_file="$PROJECT_DIR/.claude/active_workflow"
    [ -f "$wf_file" ] && wf=$(tr -d '[:space:]' < "$wf_file")
    # Arbeit ohne Workflow (Store-Bilder, #870): LOOSEENDS_PROOF_NAME nennt den Ablageordner, gleiche Namensprüfung.
    [ -z "$wf" ] && wf="${LOOSEENDS_PROOF_NAME:-}"
    [ -z "$wf" ] && { error "Kein aktiver Workflow (.claude/active_workflow) und kein LOOSEENDS_PROOF_NAME, Beleg hätte keinen Ablageort"; return 1; }
    # Der Name wird Pfadbestandteil und landet in `rm -rf`: nur ein einzelner Ordnername ist erlaubt (#166).
    if ! [[ "$wf" =~ ^[A-Za-z0-9._-]+$ ]] || [[ "$wf" == "." || "$wf" == ".." || "$wf" == *..* ]]; then
        error "Ungültiger Workflow-Name '$wf' (.claude/active_workflow): erlaubt sind Buchstaben, Ziffern, . _ -, ohne '..'"
        return 1
    fi
    local art="docs/artifacts/$wf"; local run="$art/simulator-run"
    cd "$PROJECT_DIR"
    # Erst die Sperre, dann aufräumen (#341): ein wartender Lauf löschte sonst das Ergebnisbündel des laufenden.
    acquire_testlock "test-proof"
    rm -rf "$art/simulator-run.txt" "$run"   # ein alter grüner Beleg darf keinen roten Lauf überleben
    mkdir -p "$run"
    cmd_generate; cmd_boot
    local id; id=$(sim_id)
    info "UI-Test mit Beleg: $1 → $art/simulator-run.txt"
    # Mitteilungstests (#295): `add` aus der App scheitert im iOS-27-Simulator (UNErrorDomain 2003),
    # also spielt der Lauf die Datei aus LOOSEENDS_PUSH alle 5 s per simctl push ein.
    local push_pid=""
    if [ -n "${LOOSEENDS_PUSH:-}" ]; then
        [ -f "$LOOSEENDS_PUSH" ] || { release_testlock; error "LOOSEENDS_PUSH: $LOOSEENDS_PUSH fehlt"; return 1; }
        export TEST_RUNNER_LOOSEENDS_PUSH_FEED=1
        ( while true; do $SIMCTL push "$id" com.henning.looseends "$LOOSEENDS_PUSH" >/dev/null 2>&1 || true; sleep 5; done ) &
        push_pid=$!
        info "Mitteilungen aus $LOOSEENDS_PUSH alle 5 s (simctl push)"
    fi
    # Rückgabewert aus diesem Lauf festhalten (pipefail, Lehre #144); `|| rc=` hält set -e auf.
    local rc=0
    # Watch (#409): App vorher deinstallieren, sonst hängt der Testläufer (developer.apple.com/forums/thread/805060).
    [ -n "${WATCH_APP_ID:-}" ] && { $SIMCTL uninstall "$id" "$WATCH_APP_ID" 2>/dev/null || true; }
    run_xcodebuild test -project "$PROJECT" -scheme "$SCHEME" -destination "platform=$SIM_OS Simulator,id=$id" \
        -only-testing:"$UI_TARGET/$1" -parallel-testing-enabled NO -disable-concurrent-destination-testing \
        -resultBundlePath "$run/run.xcresult" || rc=$?
    [ -n "$push_pid" ] && { kill "$push_pid" 2>/dev/null || true; }
    local endline; endline=$(grep -E '^\*\* TEST (SUCCEEDED|FAILED) \*\*' "$BUILD_LOG" | tail -1 || true)
    release_testlock
    local prc=0
    python3 scripts/sim_proof.py "$wf" "$1" "$run/run.xcresult" "${endline:-unbekannt}" \
        "scripts/sim.sh test-proof $1" "$rc" || prc=$?
    [ "$rc" -ne 0 ] && { error "UI-Test fehlgeschlagen (xcodebuild $rc), Beleg: $art/simulator-run.txt"; return "$rc"; }
    [ "$prc" -ne 0 ] && { error "Beleg ungültig (sim_proof $prc): $art/simulator-run.txt"; return "$prc"; }
    success "UI-Test bestanden, Beleg: $art/simulator-run.txt"
}

# Watch-UI-Test mit demselben Beleg (#409): watchOS-Simulator mit Laufzeit ≥ Target, eigenes Schema.
cmd_watch_test_proof() {
    SIM_OS="watchOS"; SIM_FAMILY="Apple Watch"; SIM_NAME="${LOOSEENDS_WATCH_SIM:-Apple Watch Series 12 (46mm)}"
    SCHEME="LooseEndsWatch"; UI_TARGET="LooseEndsWatchUITests"; WATCH_APP_ID="com.henning.looseends.watchkitapp"
    cmd_test_proof "$@"
}

# Apple-Watch-Store-Bilder (#742): Foto-Test im Watch-Simulator, dann nach docs/store/screenshots/<lang>/watch/ samt Manifest.
cmd_store_watch() {
    # Sprache (#842): de (Standard) oder en; sie wird Pfadbestandteil, also vor jedem Simulatorstart geprüft.
    local lang="${LOOSEENDS_UI_LANG:-de}"
    case "$lang" in
        de|en) ;;
        *) error "Unbekannte Sprache '$lang' für store-watch (nur de oder en)"; return 1 ;;
    esac
    export LOOSEENDS_UI_LANG="$lang"   # run_xcodebuild reicht sie nur gesetzt an den Test durch
    local out="docs/store/screenshots/$lang"
    cd "$PROJECT_DIR"
    trap 'store_restore_lang; release_testlock' EXIT
    trap 'exit 130' INT TERM
    SIM_OS="watchOS"; SIM_FAMILY="Apple Watch"; SIM_NAME="${LOOSEENDS_WATCH_SIM:-Apple Watch Series 12 (46mm)}"
    acquire_testlock "store-watch"   # der Simulator wird umgestellt; cmd_test holt dieselbe Sperre erneut (reentrant)
    cmd_boot; local id; id=$(sim_id); [ -n "$id" ] || { error "Kein Simulator '$SIM_NAME'"; return 1; }
    store_set_lang "$id" "$lang" || { error "Systemsprache von '$SIM_NAME' nicht auf $lang umgestellt"; return 1; }
    local tmp; tmp=$(mktemp -d)
    cmd_watch_test WatchCaptureUITests/testPhotographStoreScreens
    local result; result=$(ls -dt "$SESSION_DERIVED_DATA"/Logs/Test/Test-LooseEndsWatch-*.xcresult | head -1)
    xcrun xcresulttool export attachments --path "$result" --output-path "$tmp"
    python3 scripts/store_screenshots.py --watch "$out" "$tmp"
    rm -rf "$tmp"
    success "Watch-Store-Bilder ($lang) in $out/watch/"
}

# Watch-UI-Test ohne Beleg (Bilder, Sichtprüfung): derselbe Simulator wie `watch-test-proof`, kein Workflow nötig.
cmd_watch_test() {
    [ -z "${1:-}" ] && { error "Usage: ./scripts/sim.sh watch-test Class[/test]"; return 1; }
    SIM_OS="watchOS"; SIM_FAMILY="Apple Watch"; SIM_NAME="${LOOSEENDS_WATCH_SIM:-Apple Watch Series 12 (46mm)}"
    SCHEME="LooseEndsWatch"; UI_TARGET="LooseEndsWatchUITests"; WATCH_APP_ID="com.henning.looseends.watchkitapp"
    cmd_test "$@"
}

cmd_launch() {
    acquire_testlock "launch"; cmd_boot
    local id; id=$(sim_id)
    local app="$SESSION_DERIVED_DATA/Build/Products/Debug-iphonesimulator/LooseEnds.app"
    [ -d "$app" ] || { error "Erst bauen: ./scripts/sim.sh build"; return 1; }
    local bundle; bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
    $SIMCTL terminate "$id" "$bundle" 2>/dev/null || true
    $SIMCTL install "$id" "$app"
    $SIMCTL launch "$id" "$bundle" "$@"
    success "App gestartet ($bundle)."
}

# --- Stufe 2: Hennings echtes iPhone ---------------------------------------
# Was der Simulator prinzipiell nicht kann: Apple Intelligence auf dem Gerät,
# CloudKit-Sync zwischen Geräten, Watch, Action Button, Widgets, Mikrofon. Und:
# signierte Builds laufen durch Provisioning und Entitlements — genau dort lag
# der App-Group-Absturz (#55), den der unsignierte Simulator-Build nicht zeigt.
# Erst laufen lassen, wenn Unit-Tests, UI-Tests und der Simulator grün sind.

# Erstes verbundenes physisches iOS-Gerät, oder LOOSEENDS_DEVICE.
device_id() {
    if [ -n "${LOOSEENDS_DEVICE:-}" ]; then echo "$LOOSEENDS_DEVICE"; return; fi
    $DEVICECTL list devices 2>/dev/null | python3 -c '
import re, sys
for line in sys.stdin:
    if "physical" not in line: continue
    m = re.search(r"([0-9A-F]{8}-[0-9A-F]{16})\s+\(UDID\)\s+(\S+)", line)
    if m and m.group(2) != "unavailable":
        print(m.group(1)); break'
}

device_derived_data() {
    echo "$DERIVED_DATA/LooseEnds-device-${SESSION_ID}"
}

require_device() {
    local id; id=$(device_id)
    [ -z "$id" ] && { error "Kein verbundenes iPhone. Gerät entsperren und im selben WLAN halten."; return 1; }
    echo "$id"
}

cmd_device_status() {
    local id; id=$(require_device) || return 1
    info "Gerät: $id"
    $DEVICECTL device info details --device "$id" 2>&1 |
        grep -E "Device State|Transport Type|Marketing Name|Platform|OS Version" || true
}

# Signierte Gerätebauten nutzen nur die gespeicherten Profile (#156). Kein -allowProvisioningUpdates:
# es meldet seit Xcode 16 die Anmeldung in Xcode ab (Apple-Forum 765741, 765893). Kein API-Schlüssel:
# er kann keine neuen Entwicklungsprofile anlegen (Forum 763225, Lauf 36822132719). Neue Kennungen,
# Fähigkeiten oder abgelaufene Profile: einmal LOOSEENDS_REGISTER=1 (benutzt die Xcode-Anmeldung).
signed_build() {
    local id="$1" scheme="$2"; shift 2
    cd "$PROJECT_DIR"
    local args=(build -project "$PROJECT" -scheme "$scheme" -destination "id=$id"
                -derivedDataPath "$(device_derived_data)" "DEVELOPMENT_TEAM=$TEAM_ID" "$@")
    if [ "${LOOSEENDS_REGISTER:-}" = 1 ]; then
        warn "Registrierungslauf: benutzt die Anmeldung in Xcode (einmalig für neue Kennungen/Profile, #156)"
        args+=(-allowProvisioningUpdates)
    fi
    info "Signierter Build für das Gerät ($id), $scheme, Team $TEAM_ID"
    # Der Rückgabewert muss von xcodebuild kommen, nicht von xcbeautify: ohne
    # PIPESTATUS meldete die Stufe am 2026-09-28 „Gerätebuild erfolgreich“,
    # während xcodebuild „Unable to find a destination“ ausgab (#144-Abnahme).
    local rc=0
    if command -v xcbeautify >/dev/null; then
        xcodebuild "${args[@]}" 2>&1 | xcbeautify || rc=${PIPESTATUS[0]}
    else
        xcodebuild "${args[@]}" 2>&1 || rc=$?
    fi
    [ "$rc" -eq 0 ] || { error "Gerätebuild fehlgeschlagen ($scheme, xcodebuild $rc)."; return 1; }
}

cmd_device_build() {
    local id; id=$(require_device) || return 1
    ensure_project
    # Prüfkennung (#156, ADR-18): der Gerätebau installiert nie unter Hennings Kennung.
    signed_build "$id" "$SCHEME" "BUNDLE_ID_SUFFIX=.probe" "LE_DISPLAY_NAME=LE Prüfbau" || return 1
    success "Gerätebuild erfolgreich."
}

device_app_path() { echo "$(device_derived_data)/Build/Products/${1:-Debug}-iphoneos/LooseEnds.app"; }

# Startzeiten taugen nur aus Release (#22): Debug ist unoptimiert und lädt eine Debug-Dylib.
cmd_device_build_release() {
    local id; id=$(require_device) || return 1
    ensure_project
    signed_build "$id" "$SCHEME" -configuration Release "BUNDLE_ID_SUFFIX=.probe" "LE_DISPLAY_NAME=LE Prüfbau" || return 1
    $DEVICECTL device install app --device "$id" "$(device_app_path Release)" >/dev/null || {
        error "Installation fehlgeschlagen — iPhone entsperren und ins selbe WLAN holen."; return 1; }
    success "Release-Prüfbau installiert."
}

# Zahl der Läufe in der Messdatei des Prüfbaus. Nur lesend. 0 nur, wenn die Auflistung gelingt und
# die Datei fehlt; scheitert Auflistung oder Abruf (gesperrt, nicht erreichbar), Abbruch mit Fehler.
launch_runs_on_device() {
    local id="$1" bundle="$2" dest="$3" list="$3.list.json"
    local where=(--device "$id" --domain-type appDataContainer --domain-identifier "$bundle")
    rm -f "$dest" "$list"
    $DEVICECTL device info files "${where[@]}" --username mobile --subdirectory Documents --no-recurse \
        -q --json-output "$list" >/dev/null 2>&1 || { error "Messdatei nicht abrufbar (Auflistung) — iPhone entsperren."; return 1; }
    local has; has=$(python3 -c 'import json,sys; print(int(any(f["name"] == "launch-timings.json" for f in json.load(open(sys.argv[1]))["result"]["files"])))' "$list") \
        || { error "Auflistung der Messdatei unlesbar ($list)."; return 1; }
    [ "$has" = 1 ] || { echo 0; return; }
    $DEVICECTL device copy from "${where[@]}" --user mobile --source "Documents/launch-timings.json" \
        --destination "$dest" >/dev/null 2>&1 || { error "Messdatei nicht abrufbar (Kopie) — iPhone entsperren."; return 1; }
    python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "$dest"
}

# n Kaltstarts per devicectl mit -measureLaunch (#22). Ausschließlich die Prüfkennung.
cmd_launch_measure() {
    local n="${1:?Anzahl der Läufe fehlt}"
    local id; id=$(require_device) || return 1
    # Gemessen wird genau dieser Stand: sonst startete ein zuvor installierter Debug-Prüfbau (F001).
    cmd_device_build_release || return 1
    local app; app=$(device_app_path Release)
    local bundle; bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
    [[ "$bundle" == *.probe ]] || { error "$bundle ist nicht die Prüfkennung — Abbruch."; return 1; }
    local out="$PROJECT_DIR/build/launch-timings"; mkdir -p "$out"
    local file="$out/launch-timings.json"
    info "Konfiguration: Release ($app)"
    local count; count=$(launch_runs_on_device "$id" "$bundle" "$file") || return 1
    for ((i = 1; i <= n; i++)); do
        info "Kaltstart $i/$n ($bundle, bisher $count Läufe)"
        local rc=0
        $DEVICECTL device process launch --terminate-existing --device "$id" "$bundle" -measureLaunch 2>&1 | tail -3 || rc=${PIPESTATUS[0]}
        [ "$rc" -eq 0 ] || { error "Start abgelehnt (devicectl $rc) — iPhone entsperren, dann erneut."; return 1; }
        local waited=0 now="$count"
        while [ "$now" -le "$count" ]; do
            [ "$waited" -lt 30 ] || { error "Lauf $i: nach 30 s kein neuer Eintrag in der Messdatei."; return 1; }
            sleep 2; waited=$((waited + 2))
            now=$(launch_runs_on_device "$id" "$bundle" "$file") || return 1
        done
        count="$now"
    done
    python3 -c 'import json,sys
for r in json.load(open(sys.argv[1])):
    print(r["kind"], r["zeroPoint"], "total", r["sections"].get("total"), "firstBuffer", r["points"].get("firstBuffer"))' "$file"
    success "$count Läufe (Release) in build/launch-timings/launch-timings.json"
}

# Installieren geht auch bei gesperrtem iPhone; Starten braucht ein entsperrtes.
cmd_device_install() {
    local id; id=$(require_device) || return 1
    local app; app=$(device_app_path)
    [ -d "$app" ] || { error "Erst bauen: ./scripts/sim.sh device-build"; return 1; }
    info "Installiere drahtlos auf $id"
    $DEVICECTL device install app --device "$id" "$app" >/dev/null || {
        error "Installation fehlgeschlagen — iPhone entsperren und ins selbe WLAN holen."
        return 1
    }
    success "Installiert."
}

cmd_device_launch() {
    local id; id=$(require_device) || return 1
    local bundle; bundle=$(plutil -extract CFBundleIdentifier raw "$(device_app_path)/Info.plist")
    # `| tail -3` lieferte den Rückgabewert von tail, nie den von devicectl —
    # der Fehlerzweig war damit unerreichbar (#144-Abnahme, 2026-09-28).
    $DEVICECTL device process launch --terminate-existing --device "$id" "$bundle" 2>&1 | tail -3
    [ "${PIPESTATUS[0]}" -eq 0 ] || {
        error "Start abgelehnt — meist ist das iPhone gesperrt. Entsperren, dann erneut."
        return 1
    }
    success "Gestartet ($bundle)."
}

cmd_device() { cmd_device_build && cmd_device_install && cmd_device_launch; }

# Live-Logausgabe vom echten Gerät: das, was bei einem TestFlight-Build fehlt.
cmd_device_console() {
    local seconds="${1:-30}"
    cmd_device_build && cmd_device_install || return 1
    local id; id=$(require_device) || return 1
    local bundle; bundle=$(plutil -extract CFBundleIdentifier raw "$(device_app_path)/Info.plist")
    info "Starte mit Konsole, lese ${seconds}s mit"
    timeout "$seconds" $DEVICECTL device process launch \
        --terminate-existing --console --device "$id" "$bundle" 2>&1
    # 124 heißt: timeout hat die Konsole planmäßig beendet — das ist der Normalfall.
    # Jeder andere Wert ist ein abgelehnter Start und darf nicht als Erfolg durchgehen.
    local rc=$?
    case "$rc" in
        0|124) success "Konsole beendet." ;;
        *) error "Start mit Konsole fehlgeschlagen (devicectl $rc) — iPhone entsperren und ins selbe WLAN holen."; return 1 ;;
    esac
}

# --- Messreihen gegen das echte Modell ----------------------------------------
# Gemessen wird in der Labor-App auf dem iPhone, nicht in einem Testlauf: ein Testlauf belegt
# das Gerät am Stück und entsperrt, bis er fertig ist. Henning benutzt sein iPhone den ganzen
# Tag. Die Labor-App misst in Scheiben, sichert nach jedem Satz und macht später weiter.
LAB_SCHEME="LooseEndsLab"
LAB_BUNDLE="com.henning.looseends.lab"
LAB_RESULTS="Measurement/results"

# Hennings Rohsatz-Datei (#88 B1a) ist gitignoriert und liegt nur im Hauptordner. Fehlt sie im Arbeitsstand
# (Worktree), wird sie von dort verlinkt — nie überschrieben, nie bei eigener Datei. Ins Bündel kommt sie über
# das Skript im Lab-Ziel (project.yml), das beim Bau prüft, ob sie da ist; ein älteres Projekt kennt dieses
# Skript noch nicht, deshalb erzeugt `cmd_lab` das Projekt vor jedem Bau neu.
link_rawtexts_from_main() {
    local rel="docs/reference/loose-ends-rawtexts.json"
    local own="$PROJECT_DIR/$rel"
    if [ -e "$own" ] || [ -L "$own" ]; then return 1; fi
    local common; common=$(git -C "$PROJECT_DIR" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) \
        || { info "Hauptordner nicht ermittelbar, Rohsatz-Datei nicht verlinkt."; return 1; }
    local main="$(dirname "$common")/$rel"
    [ "$main" = "$own" ] && return 1
    [ -f "$main" ] || { info "Keine Rohsatz-Datei im Hauptordner, der Läufer meldet „fehlt“."; return 1; }
    ln -s "$main" "$own" && info "Rohsatz-Datei aus dem Hauptordner verlinkt."
}

cmd_lab() {
    local id; id=$(require_device) || return 1
    link_rawtexts_from_main || true
    # Immer neu erzeugen, nicht nur bei fehlendem Projekt: ein älteres Projekt hätte das Rohsatz-Skript nicht.
    cmd_generate || return 1
    signed_build "$id" "$LAB_SCHEME" || { error "Labor-App nicht gebaut"; return 1; }
    local app="$(device_derived_data)/Build/Products/Debug-iphoneos/LooseEndsLab.app"
    [ -d "$app" ] || { error "Labor-App nicht gebaut"; return 1; }
    $DEVICECTL device install app --device "$id" "$app" >/dev/null
    success "Labor-App installiert."
}

# Holt die Ergebnisdatei aus dem App-Container. Braucht nur, dass das iPhone im WLAN ist:
# kein Kabel, kein Xcode, kein Handgriff.
cmd_lab_fetch() {
    local id; id=$(require_device) || return 1
    local name="${1:-date-title}"
    mkdir -p "$PROJECT_DIR/$LAB_RESULTS"
    info "Hole $name.json vom iPhone"
    if ! $DEVICECTL device copy from --device "$id" --user mobile \
            --domain-type appDataContainer --domain-identifier "$LAB_BUNDLE" \
            --source "Documents/$name.json" \
            --destination "$PROJECT_DIR/$LAB_RESULTS/$name.json" 2>&1 | tail -3; then
        warn "Nichts abzuholen - die Labor-App hat noch nicht gemessen."
        return 1
    fi
    python3 "$PROJECT_DIR/scripts/measurement-summary.py" "$PROJECT_DIR/$LAB_RESULTS/$name.json" || true
    success "Ergebnisse in $LAB_RESULTS/$name.json"
}

# Startet den Messlauf vom Mac aus, für den Nachweis: das iPhone muss entsperrt sein und bleibt
# es während der Messung (die App hält den Bildschirm wach). Start und Stopp stehen Mac-seitig
# im Protokoll, damit ein Fehlversuch in der Ergebnisdatei gegen den Ablauf hier abgeglichen
# werden kann statt geraten. Nach Ablauf wird die App beendet; jeder Satz ist bis dahin gesichert.
cmd_lab_run() {
    local id; id=$(require_device) || return 1
    local seconds="${1:-40}"
    command -v timeout >/dev/null || { error "timeout fehlt: brew install coreutils"; return 1; }
    mkdir -p "$PROJECT_DIR/$LAB_RESULTS"
    local log="$PROJECT_DIR/$LAB_RESULTS/lab-run.log"
    echo "$(date '+%Y-%m-%dT%H:%M:%S%z') start  --measure, ${seconds}s geplant" >> "$log"
    info "Messlauf auf dem iPhone, ${seconds}s"
    # Der Ausgang steht im Protokoll, wie er war — nicht, wie er sein sollte: 124 heißt, die Zeit
    # lief ab und das Signal ging an die App (devicectl reicht es weiter); 0 heißt, die App hat
    # sich vorher selbst beendet; alles andere ist ein Fehler des Starts oder der Verbindung.
    # `set -e` würde die Funktion bei einem Fehlschlag des Starts sofort verlassen, bevor der
    # Ausgang im Protokoll steht — deshalb der Status über `&& … ||`.
    local out status=0
    out=$(timeout "$seconds" $DEVICECTL device process launch --terminate-existing --console \
        --device "$id" "$LAB_BUNDLE" --measure 2>&1) || status=$?
    local stamp; stamp=$(date '+%Y-%m-%dT%H:%M:%S%z')
    if echo "$out" | grep -q "BSErrorCodeDescription = Locked"; then
        echo "$stamp abort  iPhone gesperrt, App nicht gestartet" >> "$log"
        warn "iPhone ist gesperrt - der Messlauf kann nur bei entsperrtem Gerät starten."
        return 1
    fi
    case "$status" in
        124) echo "$stamp stop   Zeit abgelaufen, App per Signal beendet" >> "$log" ;;
        0)   echo "$stamp ended  App hat sich selbst beendet: $(echo "$out" | tail -1)" >> "$log" ;;
        *)   echo "$stamp error  devicectl Exit $status: $(echo "$out" | tail -1)" >> "$log"
             error "Start fehlgeschlagen (Exit $status)"; echo "$out" | tail -5; return 1 ;;
    esac
    cmd_lab_fetch
}

# Ein Start der Latenzreihe (#534 Schnitt 2): neuer Prozess, sechs Notizen zweimal, die App beendet sich nach dem
# letzten Satz selbst. Danach liegt die Ergebnisdatei im Repo, sonst Abbruch mit Meldung.
lab_latency_launch() {
    local id="$1" name="$2" dest="$3"
    local out status=0
    out=$(timeout 300 $DEVICECTL device process launch --terminate-existing --console --device "$id" "$LAB_BUNDLE" \
        --measure --corpus latency-corpus --runs 2 --result "$name" \
        --context-words Computer,Telefon,Haus,Garten,Unterwegs,Besorgung --exit-when-done 2>&1) || status=$?
    if echo "$out" | grep -q "BSErrorCodeDescription = Locked"; then
        error "iPhone ist gesperrt — entsperren, dann erneut."; return 1
    fi
    case "$status" in
        0) ;;
        124) error "$name: nach 300 s nicht beendet — Abbruch."; return 1 ;;
        *) error "$name: Start fehlgeschlagen (devicectl $status)"; echo "$out" | tail -5; return 1 ;;
    esac
    $DEVICECTL device copy from --device "$id" --user mobile --domain-type appDataContainer \
        --domain-identifier "$LAB_BUNDLE" --source "Documents/$name.json" --destination "$dest" >/dev/null 2>&1 || true
    [ -s "$dest" ] || { error "$name: Ergebnisdatei fehlt ($dest)."; return 1; }
    # Eine alte oder halbe Datei zählt nicht als Start (#534 F002): 6 Notizen × 2 Läufe.
    local count
    count=$(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1])).get("results", [])))' "$dest") || {
        error "$name: Ergebnisdatei nicht lesbar ($dest)."; return 1; }
    [ "$count" -ge 12 ] || { error "$name: nur $count von 12 Aufrufen in $dest — Abbruch."; return 1; }
}

# Latenz des Modells auf dem iPhone (#534 Schnitt 2): Labor-App einmal bauen und installieren, dann n Starts
# nacheinander, je Start 12 Aufrufe (1 kalt, 11 warm). Nur die Labor-App, keine andere Kennung.
cmd_lab_latency() {
    local n="${1:-}"
    [[ "$n" =~ ^[1-9][0-9]*$ ]] || { error "Aufruf: sim.sh lab-latency <n> (n Starts, z. B. 10)"; return 1; }
    command -v timeout >/dev/null || { error "timeout fehlt: brew install coreutils"; return 1; }
    local id; id=$(require_device) || return 1
    ensure_project
    signed_build "$id" "$LAB_SCHEME" || { error "Labor-App nicht gebaut"; return 1; }
    local app="$(device_derived_data)/Build/Products/Debug-iphoneos/LooseEndsLab.app"
    local bundle; bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist") || { error "Labor-App nicht gebaut"; return 1; }
    [ "$bundle" = "$LAB_BUNDLE" ] || { error "$bundle ist nicht die Labor-App — Abbruch."; return 1; }
    # Erst deinstallieren, damit der Container leer ist (#534 F002): eine fertige latency-NN.json aus einer früheren
    # Reihe ließe die App sofort enden, und das Skript holte alte Werte als neue. Nur die Labor-App.
    local rm_out rm_status=0
    rm_out=$($DEVICECTL device uninstall app --device "$id" "$LAB_BUNDLE" 2>&1) || rm_status=$?
    if [ "$rm_status" -ne 0 ] && ! echo "$rm_out" | grep -qiE "not installed|no app|not found|could not be found"; then
        error "Labor-App nicht deinstalliert (devicectl $rm_status)"; echo "$rm_out" | tail -5; return 1
    fi
    $DEVICECTL device install app --device "$id" "$app" >/dev/null || {
        error "Installation fehlgeschlagen — iPhone entsperren und ins selbe WLAN holen."; return 1; }
    local out="$PROJECT_DIR/docs/artifacts/534-modell-latenz/iphone"
    mkdir -p "$out"
    local i name
    for i in $(seq 1 "$n"); do
        name="latency-$(printf '%02d' "$i")"
        info "Start $i/$n ($name)"
        rm -f "$out/$name.json"
        lab_latency_launch "$id" "$name" "$out/$name.json" || return 1
    done
    python3 "$PROJECT_DIR/scripts/latency_summary.py" "$out"
}

# Quelle der persönlichen Sätze für den Gerätekorpus (#71): gitignoriert, liegt nur im Hauptordner.
guardrail_focusblox_corpus() {
    echo "${LOOSEENDS_FOCUSBLOX_CORPUS:-/Users/hem/Developer/loose-ends/docs/reference/focusblox-corpus.json}"
}

# Scheiben des Guardrail-Laufs (#71 Schnitt 2b-2): je Scheibe ein Start unter timeout (20 min), danach die
# Ergebnisdatei holen und zählen. Bis alle Aufrufe gemessen sind, höchstens 6 Scheiben; der Stand bleibt auf dem Gerät.
lab_guardrail_slices() {
    local id="$1" want="$2" dest="$3"; shift 3
    local slice out status done_count=0
    for slice in 1 2 3 4 5 6; do
        info "Scheibe $slice/6: $done_count von $want Aufrufen gemessen"
        status=0
        out=$(timeout 1200 xcrun devicectl device process launch --terminate-existing --console --device "$id" \
            "$LAB_BUNDLE" "$@" 2>&1) || status=$?
        if echo "$out" | grep -q "BSErrorCodeDescription = Locked"; then
            error "iPhone ist gesperrt — entsperren, dann erneut; der Lauf setzt fort."; return 1
        fi
        case "$status" in
            0|124) ;;
            *) error "Scheibe $slice: Start fehlgeschlagen (devicectl $status)"; echo "$out" | tail -5; return 1 ;;
        esac
        xcrun devicectl device copy from --device "$id" --user mobile --domain-type appDataContainer \
            --domain-identifier "$LAB_BUNDLE" --source "Documents/guardrail-iphone.json" --destination "$dest" >/dev/null 2>&1 || true
        [ -s "$dest" ] || { error "Scheibe $slice: Ergebnisdatei fehlt ($dest)."; return 1; }
        done_count=$(python3 -I "$PROJECT_DIR/scripts/guardrail_corpus.py" count "$dest") || {
            error "Ergebnisdatei nicht lesbar ($dest)."; return 1; }
        [ "$done_count" -ge "$want" ] && { success "Alle $want Aufrufe gemessen."; return 0; }
    done
    error "Nach 6 Scheiben $done_count von $want Aufrufen — Abbruch; ein erneuter Aufruf setzt fort."
    return 1
}

# Guardrail-Rate auf dem iPhone (#71 Schnitt 2b-2): nur nach Hennings wörtlichem „jetzt ist ein Test möglich“.
# Fasst nur die Labor-App an, deinstalliert nichts (der Läufer setzt einen begonnenen Lauf fort).
cmd_lab_guardrail() {
    local dry=0
    case "${1:-}" in
        --dry-run) dry=1 ;;
        "") ;;
        *) error "Aufruf: sim.sh lab-guardrail [--dry-run]"; return 1 ;;
    esac
    local tmp="${TMPDIR:-/tmp}"; tmp="${tmp%/}"
    local scratch="$tmp/loose-ends-71-guardrails"
    local corpus="$scratch/guardrail-geraet.json" result="$scratch/guardrail-iphone.json"
    local script="$PROJECT_DIR/scripts/guardrail_corpus.py" focusblox; focusblox=$(guardrail_focusblox_corpus)
    [ -f "$focusblox" ] || { error "FocusBlox-Korpus fehlt ($focusblox); LOOSEENDS_FOCUSBLOX_CORPUS setzen."; return 1; }
    python3 -I "$script" build "$focusblox" "$corpus" || { error "Gerätekorpus nicht gebaut."; return 1; }
    local calls
    calls=$(python3 -I -c 'import json,sys; print(2 * len(json.load(open(sys.argv[1]))))' "$corpus") || {
        error "Gerätekorpus nicht lesbar ($corpus)."; return 1; }
    info "$calls Aufrufe (je Text 2 Durchläufe), geschätzt $(( (calls * 483 + 5999) / 6000 )) Minuten reine Modellzeit (Median 4,83 s, höchstens 25 s je Aufruf)."
    info "iPhone entsperrt lassen, im selben WLAN."
    [ "$dry" -eq 1 ] && { success "Trockenlauf: Korpus unter $corpus, nichts auf dem Gerät."; return 0; }
    command -v timeout >/dev/null || { error "timeout fehlt: brew install coreutils"; return 1; }
    local id; id=$(require_device) || return 1
    ensure_project
    signed_build "$id" "$LAB_SCHEME" || { error "Labor-App nicht gebaut"; return 1; }
    local app="$(device_derived_data)/Build/Products/Debug-iphoneos/LooseEndsLab.app"
    local bundle; bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist") || { error "Labor-App nicht gebaut"; return 1; }
    [ "$bundle" = "$LAB_BUNDLE" ] || { error "$bundle ist nicht die Labor-App — Abbruch."; return 1; }
    xcrun devicectl device install app --device "$id" "$app" >/dev/null || {
        error "Installation fehlgeschlagen — iPhone entsperren und ins selbe WLAN holen."; return 1; }
    xcrun devicectl device copy to --device "$id" --user mobile --domain-type appDataContainer \
        --domain-identifier "$LAB_BUNDLE" --source "$corpus" --destination Documents/guardrail-geraet.json >/dev/null || {
        error "Korpus nicht in die Labor-App kopiert."; return 1; }
    rm -f "$result"  # Fortsetzungsstand liegt auf dem Gerät; ein gescheiterter Abruf endet so als „Ergebnisdatei fehlt“
    lab_guardrail_slices "$id" "$calls" "$result" --measure --corpus guardrail-geraet --runs 2 --result guardrail-iphone \
        --count-failures --exit-when-done --context-words Computer,Telefon,Haus,Garten,Unterwegs,Besorgung || return 1
    local raw="$PROJECT_DIR/docs/artifacts/71-guardrails/iphone-rohdaten.json" summary="$scratch/iphone-auswertung.txt"
    rm -f "$scratch/iphone-rohdaten.json" "$summary"
    TEST_RUNNER_LOOSEENDS_GUARDRAIL_IPHONE_RESULT="$result" TEST_RUNNER_LOOSEENDS_GUARDRAIL_CORPUS="$corpus" \
        TEST_RUNNER_LOOSEENDS_GUARDRAIL_OUT="$scratch/iphone-rohdaten.json" TEST_RUNNER_LOOSEENDS_GUARDRAIL_LOCAL="$summary" \
        cmd_sim_unit IphoneGuardrailReportTests || { error "Berichttest fehlgeschlagen: $BUILD_LOG"; return 1; }
    [ -s "$scratch/iphone-rohdaten.json" ] && [ -s "$summary" ] || {
        error "Bericht nicht geschrieben ($scratch/iphone-rohdaten.json, $summary)."; return 1; }
    mkdir -p "$(dirname "$raw")" && mv "$scratch/iphone-rohdaten.json" "$raw" || {
        error "Rohdaten nicht nach $raw verschoben."; return 1; }
    success "Rohdaten: $raw"
    info "Lokale Auswertung (nicht im Repo): $summary"
}

cmd_report() {
    ensure_project
    info "Bericht aus den geholten Ergebnissen"
    cmd_unit "DateTitleReportTests"
    success "Bericht in docs/reference/."
}

cmd_screenshot() {
    local out="${1:-/tmp/sim_screenshot.png}"; local id; id=$(sim_id)
    rm -f "$out"; $SIMCTL io "$id" screenshot "$out" 2>/dev/null
    [ -f "$out" ] && success "Screenshot: $out" || { error "Screenshot fehlgeschlagen"; return 1; }
}

# Täuscht dem Simulator einen Standort vor (#241 Schnitt 3b): der echte Weg von „Aktueller Ort“ ohne
# feste Ersatzumsetzung. `clear` hebt ihn wieder auf.
cmd_location() {
    local id; id=$(sim_id)
    [ -n "$id" ] || { error "Kein passender Simulator"; return 1; }
    if [ "${1:-}" = "clear" ]; then
        $SIMCTL location "$id" clear && success "Standort aufgehoben."
        return
    fi
    local lat="${1:-}" lon="${2:-}"
    local number='^-?[0-9]+([.][0-9]+)?$'
    if ! [[ "$lat" =~ $number && "$lon" =~ $number ]]; then
        error "Usage: ./scripts/sim.sh location <breite> <länge>  (z. B. 53.5561 9.9285) | location clear"; return 1
    fi
    $SIMCTL location "$id" set "$lat,$lon" && success "Standort: $lat, $lon"
}

# App-Store-Bilder (#742): je Simulator Statusleiste 9:41/voll, StoreScreenshotsTests per test-proof, Anhänge aus dem
# Ergebnisbündel exportieren; die Statusleiste wird auch bei Fehlschlag oder Abbruch zurückgesetzt (trap).
STORE_BARS=""
store_clear_bars() { local id; for id in $STORE_BARS; do $SIMCTL status_bar "$id" clear 2>/dev/null || true; done; STORE_BARS=""; }

# Systemsprache des Simulators (#842): Datum und Uhrzeit der Statusleiste zeichnet SpringBoard in der Sprache des
# Simulators, nicht in der der App (Startargumente), und `status_bar override` übersetzt sie nicht. Weicht sie von der
# Laufsprache ab, wird sie per `defaults write -g` umgestellt und der Simulator neu gestartet (dieselben Schlüssel
# AppleLanguages/AppleLocale wie fastlane snapshot `localize_simulator`); nach dem Gerät und im EXIT-Trap kommt der
# alte Stand zurück, die Simulatoren teilen sich alle Sitzungen.
STORE_LANG_RESTORE=""   # je umgestelltem Simulator "<id>|<sprachen, mit Komma>|<locale>"; "-" = war nicht gesetzt
store_sim_read() {
    local value; value=$($SIMCTL spawn "$1" defaults read -g "$2" 2>/dev/null | tr -d ' ()"' | tr '\n' ',' | tr -s ',') || value=""
    value="${value#,}"; value="${value%,}"
    echo "${value:--}"
}
store_sim_write() {
    local id="$1" langs="$2" locale="$3"
    if [ "$langs" = "-" ]; then $SIMCTL spawn "$id" defaults delete -g AppleLanguages
    else $SIMCTL spawn "$id" defaults write -g AppleLanguages -array ${langs//,/ }; fi
    if [ "$locale" = "-" ]; then $SIMCTL spawn "$id" defaults delete -g AppleLocale
    else $SIMCTL spawn "$id" defaults write -g AppleLocale -string "$locale"; fi
}
store_sim_reboot() {
    $SIMCTL shutdown "$1" 2>/dev/null || true
    $SIMCTL boot "$1" && $SIMCTL bootstatus "$1" -b >/dev/null
}
store_set_lang() {
    local id="$1" lang="$2" locale langs now
    case "$lang" in en) locale="en_US" ;; *) locale="de_DE" ;; esac
    langs=$(store_sim_read "$id" AppleLanguages); now=$(store_sim_read "$id" AppleLocale)
    local first="${langs%%,*}"
    if [[ ( "$first" == "$lang" || "$first" == "$lang"-* ) && "$now" == "${lang}_"* ]]; then return 0; fi
    info "Simulator $id: Systemsprache $langs/$now → $lang/$locale, Neustart"
    STORE_LANG_RESTORE="$STORE_LANG_RESTORE $id|$langs|$now"   # vor dem Schreiben: ein Abbruch stellt trotzdem zurück
    store_sim_write "$id" "$lang" "$locale" && store_sim_reboot "$id"
}
store_restore_lang() {
    local entry id langs locale
    for entry in $STORE_LANG_RESTORE; do
        IFS='|' read -r id langs locale <<< "$entry"
        { store_sim_write "$id" "$langs" "$locale" && store_sim_reboot "$id"; } \
            || warn "Systemsprache von $id nicht zurückgesetzt ($langs/$locale)"
    done
    STORE_LANG_RESTORE=""
}

cmd_store_screenshots() {
    # Sprache (#842): de (Standard) oder en; sie wird Pfadbestandteil, also vor jedem Simulatorstart geprüft.
    local lang="${LOOSEENDS_UI_LANG:-de}"
    case "$lang" in
        de|en) ;;
        *) error "Unbekannte Sprache '$lang' für store-screenshots (nur de oder en)"; return 1 ;;
    esac
    export LOOSEENDS_UI_LANG="$lang"   # ohne Zuweisung liefe der Test mit der Standardsprache der Matrixklassen
    local out="docs/store/screenshots/$lang"
    cd "$PROJECT_DIR"
    trap 'store_clear_bars; store_restore_lang; release_testlock' EXIT
    trap 'exit 130' INT TERM
    local wf; wf=$(tr -d '[:space:]' < .claude/active_workflow 2>/dev/null || true)
    # Store-Bilder laufen ohne Workflow (#870): dann liegt der Beleg unter docs/artifacts/store-<Sprache>/.
    if [ -z "$wf" ]; then wf="${LOOSEENDS_PROOF_NAME:-store-$lang}"; export LOOSEENDS_PROOF_NAME="$wf"; fi
    local tmp; tmp=$(mktemp -d); local exports=() entry device id
    for entry in "iphone:iPhone 17:iPhone" "ipad:iPad Pro 13-inch (M5):iPad"; do
        IFS=: read -r device SIM_NAME SIM_FAMILY <<< "$entry"
        acquire_testlock "store-screenshots"   # test-proof gibt die Sperre nach jedem Gerät frei
        cmd_boot; id=$(sim_id); [ -n "$id" ] || { error "Kein Simulator '$SIM_NAME'"; return 1; }
        store_set_lang "$id" "$lang" || { error "Systemsprache von '$SIM_NAME' nicht auf $lang umgestellt"; return 1; }
        STORE_BARS="$STORE_BARS $id"
        $SIMCTL status_bar "$id" override --time 9:41 --batteryState discharging --batteryLevel 100 \
            --cellularMode active --cellularBars 4 --wifiBars 3
        cmd_test_proof StoreScreenshotsTests
        xcrun xcresulttool export attachments --path "docs/artifacts/$wf/simulator-run/run.xcresult" --output-path "$tmp/$device"
        cp "docs/artifacts/$wf/simulator-run.txt" "docs/artifacts/$wf/store-proof-$lang-$device.txt"
        store_clear_bars
        store_restore_lang
        exports+=("$device=$tmp/$device")
    done
    python3 scripts/store_screenshots.py --lang "$lang" "$out" "${exports[@]}"
    rm -rf "$tmp"
    success "Store-Bilder ($lang) in $out/, Belege docs/artifacts/$wf/store-proof-$lang-{iphone,ipad}.txt"
}

cmd_help() { sed -n '3,40p' "$0" | sed 's/^# \{0,1\}//'; }

COMMAND="${1:-help}"; shift 2>/dev/null || true
case "$COMMAND" in
    generate)   cmd_generate ;;
    unit)       cmd_unit "$@" ;;
    real-model) cmd_real_model ;;
    real-model-latency) cmd_real_model_latency "$@" ;;
    real-model-guardrail) cmd_real_model_guardrail ;;
    build)      cmd_build ;;
    mac-build)  cmd_mac_build ;;
    mac-schema-init) cmd_mac_schema_init ;;
    mac)        cmd_mac ;;
    sim-unit)   cmd_sim_unit "$@" ;;
    test)       cmd_test "$@" ;;
    test-proof) cmd_test_proof "$@" ;;
    watch-test-proof) cmd_watch_test_proof "$@" ;;
    watch-test) cmd_watch_test "$@" ;;
    store-watch) cmd_store_watch ;;
    store-screenshots) cmd_store_screenshots ;;
    boot)       cmd_boot ;;
    status)     cmd_status ;;
    launch)     cmd_launch "$@" ;;
    screenshot) cmd_screenshot "$@" ;;
    location)   cmd_location "$@" ;;
    device-status)  cmd_device_status ;;
    device-build)   cmd_device_build ;;
    device-build-release) cmd_device_build_release ;;
    launch-measure) cmd_launch_measure "$@" ;;
    device-install) cmd_device_install ;;
    device-launch)  cmd_device_launch ;;
    device-console) cmd_device_console "$@" ;;
    device)         cmd_device ;;
    lab)            cmd_lab ;;
    lab-run)        cmd_lab_run "$@" ;;
    lab-fetch)      cmd_lab_fetch "$@" ;;
    lab-latency)    cmd_lab_latency "$@" ;;
    lab-guardrail)  cmd_lab_guardrail "$@" ;;
    report)         cmd_report ;;
    help|--help|-h) cmd_help ;;
    *) error "Unbekannter Befehl: $COMMAND"; cmd_help; exit 1 ;;
esac
