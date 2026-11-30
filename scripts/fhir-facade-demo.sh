#!/usr/bin/env bash
# The FHIR-named façade demo, scripted on a loopback instance, so a change that breaks a step
# fails here before anyone clicks through it.
#
#   scripts/fhir-facade-demo.sh        (inside the environment that provides mix and PGPORT)
#
# What it walks, in order (each prints PASS, or stops the run with FAIL and its reason):
#
#   0. Preflight: something listens on $PGPORT, the port and the database are the demo's own.
#   1. A fresh instance: its own database, set up and seeded, served on 127.0.0.1 only.
#   2. Step 1: Encounters as of last week; finish one through the façade; the appointment's
#      single audit row for it, and the step its visit process is at.
#   3. Step 2: setting status `arrived` is refused with the façade's `because:`, naming the
#      attribute and the value.
#
# Environment:
#   FHIR_DEMO_PORT  the loopback port (default 4394)
#   FHIR_DEMO_DB    the database, created fresh and dropped at the end; its name must contain
#                   "fhirdemo" (default clinic_demo_fhirdemo)
#   FHIR_DEMO_KEEP  1 leaves the instance and database up at the end, for a manual look
#
# It never touches another instance, port or database, and stops only the server it started.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PORT="${FHIR_DEMO_PORT:-4394}"
DB="${FHIR_DEMO_DB:-clinic_demo_fhirdemo}"
LOG_DIR="$(mktemp -d "${TMPDIR:-/tmp}/fhir-facade-demo.XXXXXX")"
SERVER_LOG="$LOG_DIR/server.log"
SERVER_PID=""
STEP="preflight"

pass() { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s: %s\n' "$STEP" "$1" >&2; exit 1; }

listener_pid() {
  ss -ltnpH "sport = :$1" 2>/dev/null | sed -n 's/.*pid=\([0-9]*\).*/\1/p' | head -n1
}

# Only the process this run started: the listener on our port, and only if it runs from here.
stop_server() {
  [ -n "$SERVER_PID" ] || return 0
  [ "${FHIR_DEMO_KEEP:-0}" != 1 ] || return 0
  local pid
  pid="$(listener_pid "$PORT")"
  if [ -n "$pid" ] && [ "$(readlink "/proc/$pid/cwd")" = "$ROOT" ]; then
    kill "$pid" 2>/dev/null || true
  fi
  kill "$SERVER_PID" 2>/dev/null || true
  SERVER_PID=""
}

on_exit() {
  status=$?
  stop_server
  if [ "${FHIR_DEMO_KEEP:-0}" != 1 ] && [ -n "${DB_CREATED:-}" ]; then
    mix ecto.drop --quiet >/dev/null 2>&1 || true
  fi
  if [ "$status" -ne 0 ]; then
    printf '\nThe FHIR façade demo FAILED at step: %s\nLogs: %s\n' "$STEP" "$LOG_DIR" >&2
  else
    printf '\nThe FHIR façade demo passed. Logs: %s\n' "$LOG_DIR"
  fi
}
trap on_exit EXIT

# --- 0. preflight -----------------------------------------------------------------------------

STEP="0 preflight"
command -v mix >/dev/null || fail "mix is not on PATH"
[ -n "${PGPORT:-}" ] || fail "PGPORT is not set"
case "$DB" in *fhirdemo*) ;; *) fail "FHIR_DEMO_DB must contain \"fhirdemo\" so it can never be a shared database (got $DB)";; esac
[ -n "$(listener_pid "$PGPORT")" ] || fail "nothing listens on PGPORT=$PGPORT"
[ -z "$(listener_pid "$PORT")" ] || fail "port $PORT is already taken: set FHIR_DEMO_PORT"
pass "Postgres on :$PGPORT; port $PORT and database $DB are the demo's own"

# --- 1. a fresh loopback instance --------------------------------------------------------------

STEP="1 instance"
export MIX_ENV=dev DB_NAME="$DB" PORT="$PORT"
{
  mix ecto.drop --quiet || true
  mix ecto.create --quiet
  DB_CREATED=1
  mix ash.setup
  mix seed
} >"$LOG_DIR/setup.log" 2>&1 || fail "database setup or seed failed; see $LOG_DIR/setup.log"
pass "database $DB set up and seeded"

mix phx.server >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!
up=""
for _ in $(seq 1 90); do
  if curl -fsS -o /dev/null "http://127.0.0.1:$PORT/" 2>/dev/null; then up=1; break; fi
  kill -0 "$SERVER_PID" 2>/dev/null || fail "the server exited at boot; see $SERVER_LOG"
  sleep 2
done
[ -n "$up" ] || fail "the server did not answer on 127.0.0.1:$PORT within 3 minutes; see $SERVER_LOG"
case "$(ss -ltnH "sport = :$PORT" | awk '{print $4}')" in
  127.0.0.1:"$PORT") ;;
  *) fail "the instance is not bound to loopback only";;
esac
pass "instance up on 127.0.0.1:$PORT, loopback only"

# --- 2-3. the steps -----------------------------------------------------------------------------

STEP="2-3 façade steps"
mix run scripts/fhir_facade_demo.exs 2>&1 | tee "$LOG_DIR/steps.log"
[ "${PIPESTATUS[0]}" -eq 0 ] || fail "a step failed; see $LOG_DIR/steps.log"
