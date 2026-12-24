#!/bin/bash
# backup-status.sh: the status of both backup systems in one report.
#   1. restic -> Backblaze B2               (~/Mirko/restic/status.sh)
#   2. sync script -> NAS, Pi, Mega, Koofr  (~/Mirko/sync_script/status.sh)
#
# Usage: bs                  both reports, then a one-line verdict per system
#        bs --snapshots, -s  also list the newest restic snapshots (contacts Backblaze)
#        bs -h               this help
#
# Exit code: 0 = both fine, 1 = at least one needs attention (last run failed or
# schedule not loaded), 2 = a status.sh is missing or the option is unknown.
# Override the folders with RESTIC_DIR=... SYNC_DIR=... if they live elsewhere.
# Compatible with bash 3.2 (macOS /bin/bash).
set -uo pipefail

RESTIC_DIR="${RESTIC_DIR:-$HOME/Mirko/restic}"
SYNC_DIR="${SYNC_DIR:-$HOME/Mirko/sync_script}"

restic_args=()
for arg in "$@"; do
  case $arg in
    --snapshots | -s) restic_args=(--snapshots) ;;
    -h | --help)
      sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Unknown option: $arg (use --snapshots or -h)" >&2
      exit 2
      ;;
  esac
done

if [[ -t 1 ]]; then
  BOLD=$'\033[1m'; GREEN=$'\033[32m'; RED=$'\033[31m'; DIM=$'\033[2m'; OFF=$'\033[0m'
else
  BOLD=""; GREEN=""; RED=""; DIM=""; OFF=""
fi

worst=0       # highest exit code seen: 0 fine, 1 needs attention, 2 missing
verdicts=""   # one line per system, printed at the end

# report "<name>" "<folder>" [args for status.sh...]
# Each status.sh prints its own title and date, so no extra heading here.
report() {
  local name=$1 dir=$2 rc verdict
  shift 2
  if [[ -f "$dir/status.sh" ]]; then
    /bin/bash "$dir/status.sh" "$@"
    rc=$?
    if ((rc == 0)); then
      verdict="${GREEN}OK${OFF}"
    else
      verdict="${RED}needs attention${OFF} (status.sh exit $rc)"
      rc=1
    fi
  else
    printf '%sNo status.sh in %s%s\n' "$RED" "$dir" "$OFF"
    verdict="${RED}status.sh missing${OFF} in $dir"
    rc=2
  fi
  ((rc > worst)) && worst=$rc
  verdicts+=$(printf '  %-37s %s' "$name:" "$verdict")$'\n'
}

rule() { printf '\n%s%s%s\n\n' "$DIM" "────────────────────────────────────────────────────────────" "$OFF"; }

report "Restic -> Backblaze" "$RESTIC_DIR" "${restic_args[@]+"${restic_args[@]}"}"
rule
report "Sync script -> NAS, Pi, Mega, Koofr" "$SYNC_DIR"
rule

printf '%sSummary%s\n%s' "$BOLD" "$OFF" "$verdicts"
exit "$worst"
