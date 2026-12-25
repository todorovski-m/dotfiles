#!/bin/bash
# ob.sh: check out Obsidian notes for work on another computer, then check them back in.
#
# Usage: ob out PATH...       copy notes or folders from the vault mirror into the
#                             checkout folder (any computer). PATH is relative to the
#                             vault, e.g. PMU or Diary/2026-12-24; ".md" may be left out.
#        ob status            what is checked out and what has changed since
#        ob in [-n] [--force] put the changes back into the iCloud vault, then archive
#                             and empty the checkout folder (Mac only).
#                             -n: only show what would happen
#                             --force: skip the check that Syncthing is up to date
#        ob -h                this help
#
# Folders: vault mirror ~/Mirko/research/Obsidian (refreshed by `s`, never edit it),
#          checkout ~/Mirko/research/Obsidian-checkout (open this one as a vault),
#          archive of checked-in files ~/.local/state/ob/archive (kept 30 days).
#
# ob out keeps an untouched copy of each file in Obsidian-checkout/.ob-base, so
# ob in can tell who changed what:
#   changed only in the checkout  -> copied into iCloud
#   changed in iCloud as well     -> saved next to it as "Name (Linux).md"
#   new in the checkout           -> copied into iCloud ("(Linux)" name if taken)
#   deleted in the checkout       -> only reported; iCloud keeps the note
# Compatible with bash 3.2 and with GNU and BSD tools.
set -uo pipefail

MIRROR="${OB_MIRROR:-$HOME/Mirko/research/Obsidian}"
CHECKOUT="${OB_CHECKOUT:-$HOME/Mirko/research/Obsidian-checkout}"
ICLOUD="${OB_ICLOUD:-$HOME/Library/Mobile Documents/iCloud~md~obsidian/Documents}"
ARCHIVE="${OB_ARCHIVE:-$HOME/.local/state/ob/archive}"
SYNC_ROOT="${OB_SYNC_ROOT:-$HOME/Mirko}"   # the Syncthing folder that holds CHECKOUT
TAG="${OB_TAG:-Linux}"                   # used in conflict copy names
KEEP_DAYS=30
BASE="$CHECKOUT/.ob-base"

if [[ -t 1 ]]; then
  BOLD=$'\033[1m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; RED=$'\033[31m'; DIM=$'\033[2m'; OFF=$'\033[0m'
else
  BOLD=""; GREEN=""; YELLOW=""; RED=""; DIM=""; OFF=""
fi

# The comment block at the top of this file is the help text.
usage() { awk 'NR > 1 { if (!/^#/) exit; sub(/^# ?/, ""); print }' "$0"; }
die() { echo "${RED}$*${OFF}" >&2; exit 1; }
warn() { echo "${YELLOW}$*${OFF}" >&2; }

# Files in the checkout that ob manages: everything except ob's own base copies,
# Obsidian's settings and trash, Finder and Syncthing leftovers. NUL-separated,
# relative paths.
checkout_files() {
  [[ -d "$CHECKOUT" ]] || return 0
  local f
  find "$CHECKOUT" -mindepth 1 \
    \( -path "$CHECKOUT/.ob-base" -o -path "$CHECKOUT/.obsidian" -o -path "$CHECKOUT/.trash" \) -prune \
    -o -type f ! -name .DS_Store ! -name '.syncthing.*.tmp' ! -name '~syncthing~*.tmp' -print0 |
    while IFS= read -r -d '' f; do printf '%s\0' "${f#"$CHECKOUT"/}"; done
}

base_files() {
  [[ -d "$BASE" ]] || return 0
  local f
  find "$BASE" -type f ! -name .DS_Store -print0 |
    while IFS= read -r -d '' f; do printf '%s\0' "${f#"$BASE"/}"; done
}

same() { cmp -s "$1" "$2"; }

# iCloud leaves ".Name.md.icloud" in place of a note it has not downloaded.
icloud_placeholder() {
  local rel=$1 dir name
  dir=$(dirname "$rel"); name=$(basename "$rel")
  [[ -e "$ICLOUD/$dir/.$name.icloud" ]]
}

# "dir/Note.md" -> "dir/Note (Linux).md", or "(Linux 2)" etc. if taken.
conflict_path() {
  local path=$1 dir file stem ext cand n=2
  dir=$(dirname "$path"); file=$(basename "$path")
  if [[ "$file" == ?*.* ]]; then stem=${file%.*}; ext=".${file##*.}"; else stem=$file; ext=""; fi
  cand="$dir/$stem ($TAG)$ext"
  while [[ -e "$cand" ]]; do cand="$dir/$stem ($TAG $n)$ext"; n=$((n + 1)); done
  printf '%s' "$cand"
}

# Syncthing's view of SYNC_ROOT. Prints "STATE NEED_FILES NEED_DELETES",
# or "unknown" when Syncthing can't be asked.
syncthing_state() {
  if [[ -n "${OB_SYNCTHING_FAKE:-}" ]]; then echo "$OB_SYNCTHING_FAKE"; return; fi
  local cfg="" c key addr scheme="http" id="" line p resp state nf nd
  for c in "$HOME/Library/Application Support/Syncthing/config.xml" \
           "${XDG_STATE_HOME:-$HOME/.local/state}/syncthing/config.xml" \
           "${XDG_CONFIG_HOME:-$HOME/.config}/syncthing/config.xml"; do
    if [[ -f "$c" ]]; then cfg=$c; break; fi
  done
  if [[ -z "$cfg" ]] || ! command -v curl >/dev/null 2>&1; then echo unknown; return; fi
  key=$(sed -n 's:.*<apikey>\(.*\)</apikey>.*:\1:p' "$cfg" | head -1)
  addr=$(sed -n '/<gui /,/<\/gui>/s:.*<address>\(.*\)</address>.*:\1:p' "$cfg" | head -1)
  grep -q '<gui [^>]*tls="true"' "$cfg" && scheme="https"
  addr=${addr/0.0.0.0/127.0.0.1}
  while IFS= read -r line; do
    p=$(printf '%s' "$line" | sed 's/.* path="\([^"]*\)".*/\1/')
    p=${p/#\~/$HOME}; p=${p%/}
    if [[ "$p" == "${SYNC_ROOT%/}" ]]; then
      id=$(printf '%s' "$line" | sed 's/.* id="\([^"]*\)".*/\1/'); break
    fi
  done < <(grep -oE '<folder [^>]*>' "$cfg")
  [[ -n "$key" && -n "$addr" && -n "$id" ]] || { echo unknown; return; }
  resp=$(curl -sfk -m 5 -H "X-API-Key: $key" "$scheme://$addr/rest/db/status?folder=$id") || { echo unknown; return; }
  state=$(printf '%s' "$resp" | grep -oE '"state": *"[^"]*"' | sed 's/.*"\([^"]*\)"$/\1/')
  nf=$(printf '%s' "$resp" | grep -oE '"needFiles": *[0-9]+' | grep -oE '[0-9]+$')
  nd=$(printf '%s' "$resp" | grep -oE '"needDeletes": *[0-9]+' | grep -oE '[0-9]+$')
  [[ -n "$state" && -n "$nf" && -n "$nd" ]] || { echo unknown; return; }
  echo "$state $nf $nd"
}

# Normalise a PATH argument of ob out to a path relative to the vault.
vault_rel() {
  local p=$1
  p=${p#"$MIRROR"/}; p=${p#"$CHECKOUT"/}
  while [[ "$p" == ./* ]]; do p=${p#./}; done
  while [[ "$p" == */ ]]; do p=${p%/}; done
  case "/$p/" in
    //|*/../*|*/./*) return 1 ;;
  esac
  [[ "$p" == /* ]] && return 1
  case "$p" in
    .ob-base|.ob-base/*|.obsidian|.obsidian/*|.trash|.trash/*) return 1 ;;
  esac
  printf '%s' "$p"
}

cmd_out() {
  (( $# > 0 )) || { echo "Usage: ob out PATH... (relative to the vault, e.g. PMU or Diary/2026-12-24)" >&2; exit 2; }
  [[ -d "$MIRROR" ]] || die "Vault mirror not found: $MIRROR"
  local arg rel src f frel work base copied=0 refreshed=0 kept=0 already=0 placeholders=0 missing=0
  for arg in "$@"; do
    rel=$(vault_rel "$arg") || { warn "Skipped \"$arg\": not a path inside the vault."; missing=$((missing + 1)); continue; }
    if [[ ! -e "$MIRROR/$rel" && -f "$MIRROR/$rel.md" ]]; then rel="$rel.md"; fi
    src="$MIRROR/$rel"
    if [[ ! -e "$src" ]]; then warn "Not found in the vault mirror: $rel"; missing=$((missing + 1)); continue; fi
    while IFS= read -r -d '' f; do
      frel=${f#"$MIRROR"/}
      if [[ "$frel" == *.icloud ]]; then placeholders=$((placeholders + 1)); continue; fi
      work="$CHECKOUT/$frel"; base="$BASE/$frel"
      if [[ -e "$work" ]]; then
        if [[ -e "$base" ]] && same "$work" "$base"; then
          if same "$f" "$base"; then already=$((already + 1)); continue; fi
          refreshed=$((refreshed + 1))       # untouched in the checkout, newer in the mirror
        else
          warn "Kept your edited copy: $frel"
          kept=$((kept + 1)); continue
        fi
      else
        copied=$((copied + 1))
      fi
      if ! { mkdir -p "$(dirname "$work")" "$(dirname "$base")" && cp -p "$f" "$work" && cp -p "$f" "$base"; }; then
        die "Copy failed: $frel"
      fi
    done < <(if [[ -d "$src" ]]; then find "$src" -type f ! -name .DS_Store -print0; else printf '%s\0' "$src"; fi)
  done
  local summary="$copied new, $refreshed refreshed, $already already there"
  ((kept)) && summary="$summary, $kept kept because you had edited them"
  echo "${GREEN}Checked out:${OFF} $summary"
  ((placeholders)) && warn "$placeholders iCloud placeholder file(s) in the mirror were skipped (not downloaded on the Mac at the last \`s\`)."
  echo "${DIM}Open $CHECKOUT as a vault. Check in on the Mac with: ob in${OFF}"
  ((missing)) && exit 1
  return 0
}

cmd_status() {
  local rel n_unch=0 n_chg=0 n_new=0 n_del=0 n_both=0 on_mac=0 st
  [[ -d "$ICLOUD" ]] && on_mac=1
  echo "${BOLD}Checkout:${OFF} $CHECKOUT"
  while IFS= read -r -d '' rel; do
    if [[ -e "$BASE/$rel" ]]; then
      if same "$CHECKOUT/$rel" "$BASE/$rel"; then n_unch=$((n_unch + 1)); continue; fi
      if ((on_mac)) && [[ -e "$ICLOUD/$rel" ]] && ! same "$ICLOUD/$rel" "$BASE/$rel" && ! same "$ICLOUD/$rel" "$CHECKOUT/$rel"; then
        echo "  ${YELLOW}changed here and in iCloud${OFF}  $rel"; n_both=$((n_both + 1))
      elif ((on_mac)) && [[ ! -e "$ICLOUD/$rel" ]] && ! icloud_placeholder "$rel"; then
        echo "  ${YELLOW}changed, deleted in iCloud${OFF}  $rel"; n_both=$((n_both + 1))
      else
        echo "  ${GREEN}changed${OFF}                     $rel"; n_chg=$((n_chg + 1))
      fi
    else
      echo "  ${GREEN}new${OFF}                         $rel"; n_new=$((n_new + 1))
    fi
  done < <(checkout_files)
  while IFS= read -r -d '' rel; do
    [[ -e "$CHECKOUT/$rel" ]] && continue
    echo "  ${DIM}deleted in the checkout${OFF}     $rel"; n_del=$((n_del + 1))
  done < <(base_files)
  if (( n_unch + n_chg + n_new + n_del + n_both == 0 )); then
    echo "  Nothing checked out."
  else
    echo "  $n_chg changed, $n_new new, $n_del deleted, $n_unch unchanged$( ((on_mac)) && echo ", $n_both changed or deleted in iCloud as well (will become \"($TAG)\" copies)")"
  fi
  st=$(syncthing_state)
  case "$st" in
    unknown) echo "${BOLD}Syncthing:${OFF} status unknown on this computer" ;;
    "idle 0 0") echo "${BOLD}Syncthing:${OFF} ${GREEN}up to date${OFF}" ;;
    *) # shellcheck disable=SC2086 # split "STATE NEED_FILES NEED_DELETES"
       set -- $st; echo "${BOLD}Syncthing:${OFF} ${YELLOW}$1, $2 file(s) and $3 deletion(s) still to fetch${OFF}" ;;
  esac
}

cmd_in() {
  local dry=0 force=0 arg rel work base cur kind dest st i
  for arg in "$@"; do
    case "$arg" in
      -n|--dry-run) dry=1 ;;
      --force) force=1 ;;
      *) echo "Unknown option for ob in: $arg (use -n or --force)" >&2; exit 2 ;;
    esac
  done
  [[ -d "$ICLOUD" ]] || die "ob in runs on the Mac: no iCloud vault here ($ICLOUD)."
  [[ -d "$CHECKOUT" ]] || { echo "Nothing checked out."; return 0; }

  if ((force)); then
    warn "Skipping the Syncthing check (--force)."
  else
    st=$(syncthing_state)
    case "$st" in
      "idle 0 0") ;;
      unknown) die "Can't ask Syncthing whether ~/Mirko is up to date. Is it running? Use --force to check in anyway." ;;
      *) # shellcheck disable=SC2086 # split "STATE NEED_FILES NEED_DELETES"
         set -- $st
         die "Syncthing is still busy ($1, $2 file(s) and $3 deletion(s) to fetch). Wait until it is up to date, or use --force." ;;
    esac
  fi

  # Plan everything first, so nothing is written if a check fails.
  local kinds=() rels=() placeholders=() conflicts_st=() n_del=0
  while IFS= read -r -d '' rel; do
    work="$CHECKOUT/$rel"; base="$BASE/$rel"; cur="$ICLOUD/$rel"
    [[ "$rel" == *.sync-conflict-* ]] && conflicts_st+=("$rel")
    if icloud_placeholder "$rel"; then placeholders+=("$rel"); continue; fi
    if [[ -e "$base" ]]; then
      if same "$work" "$base"; then kind=unchanged
      elif [[ ! -e "$cur" ]]; then kind=conflict-deleted
      elif same "$cur" "$work"; then kind=same
      elif same "$cur" "$base"; then kind=update
      else kind=conflict
      fi
    else
      if [[ ! -e "$cur" ]]; then kind=new
      elif same "$cur" "$work"; then kind=same
      else kind=conflict-new
      fi
    fi
    kinds+=("$kind"); rels+=("$rel")
  done < <(checkout_files)

  if (( ${#placeholders[@]} > 0 )); then
    echo "${RED}Not downloaded from iCloud, so they can't be compared:${OFF}" >&2
    for rel in "${placeholders[@]}"; do echo "  $rel" >&2; done
    die "Nothing was changed. In Finder, right-click the vault and choose \"Keep Downloaded\", then run ob in again."
  fi

  local n_upd=0 n_new=0 n_conf=0 n_unch=0
  for (( i = 0; i < ${#kinds[@]}; i++ )); do
    rel=${rels[$i]}
    case "${kinds[$i]}" in
      update) echo "  ${GREEN}update${OFF}    $rel"; n_upd=$((n_upd + 1)) ;;
      new) echo "  ${GREEN}new${OFF}       $rel"; n_new=$((n_new + 1)) ;;
      conflict) echo "  ${YELLOW}conflict${OFF}  $rel ${DIM}(changed in iCloud too; your version is saved as a ($TAG) copy)${OFF}"; n_conf=$((n_conf + 1)) ;;
      conflict-new) echo "  ${YELLOW}conflict${OFF}  $rel ${DIM}(new here, but iCloud has a different note by that name; saved as a ($TAG) copy)${OFF}"; n_conf=$((n_conf + 1)) ;;
      conflict-deleted) echo "  ${YELLOW}conflict${OFF}  $rel ${DIM}(deleted in iCloud, changed here; saved as a ($TAG) copy)${OFF}"; n_conf=$((n_conf + 1)) ;;
      *) n_unch=$((n_unch + 1)) ;;
    esac
  done
  while IFS= read -r -d '' rel; do
    [[ -e "$CHECKOUT/$rel" ]] && continue
    echo "  ${DIM}deleted   $rel (only in the checkout; still in iCloud, delete it there yourself if you meant to)${OFF}"
    n_del=$((n_del + 1))
  done < <(base_files)
  for rel in ${conflicts_st[@]+"${conflicts_st[@]}"}; do
    warn "Syncthing conflict file, copied as a separate note: $rel"
  done
  echo "$n_upd updated, $n_new new, $n_conf conflict copies, $n_del deleted only here, $n_unch unchanged."

  if ((dry)); then echo "${DIM}Dry run: nothing was changed.${OFF}"; return 0; fi

  for (( i = 0; i < ${#kinds[@]}; i++ )); do
    rel=${rels[$i]}; work="$CHECKOUT/$rel"; cur="$ICLOUD/$rel"
    case "${kinds[$i]}" in
      update|new) dest=$cur ;;
      conflict*) dest=$(conflict_path "$cur") ;;
      *) continue ;;
    esac
    if ! { mkdir -p "$(dirname "$dest")" && cp -p "$work" "$dest"; }; then
      die "Copy into iCloud failed: $rel. The checkout folder was left as it is; fix the problem and run ob in again."
    fi
  done

  # Archive the day's files, then empty the checkout (Obsidian's settings stay).
  local stamp dest_dir entry
  stamp=$(date '+%Y-%m-%d_%H%M%S')
  dest_dir="$ARCHIVE/$stamp"
  mkdir -p "$dest_dir" || die "Can't create the archive folder $dest_dir"
  while IFS= read -r -d '' entry; do
    mv "$entry" "$dest_dir/" || die "Can't move $entry to the archive."
  done < <(find "$CHECKOUT" -mindepth 1 -maxdepth 1 ! -name .obsidian -print0)
  find "$ARCHIVE" -mindepth 1 -maxdepth 1 -type d -mtime +"$KEEP_DAYS" -exec rm -rf {} + 2>/dev/null

  echo "${GREEN}Checked in.${OFF} The checkout folder is empty again; the files are archived in $dest_dir"
  ((n_conf)) && warn "Merge the $n_conf \"($TAG)\" copies in Obsidian, then delete them."
  echo "${DIM}Run s to refresh the vault mirror in ~/Mirko.${OFF}"
  return 0
}

case "${1:-}" in
  out) shift; cmd_out "$@" ;;
  in) shift; cmd_in "$@" ;;
  status|st|"") cmd_status ;;
  -h|--help|help) usage ;;
  *) echo "Unknown command: $1 (use out, in, status or -h)" >&2; exit 2 ;;
esac
