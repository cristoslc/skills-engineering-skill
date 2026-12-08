#!/usr/bin/env bash
set -euo pipefail

# lifecycle.sh — prototype-tier lifecycle for engineered skills.
#
# Decision dl-20261208T183615-58ef: the prototype carveout.
#   - A skill may enter the prototype tier at creation, opting out of the full
#     eval discipline. Entry is recorded in the skill's frontmatter:
#     mode: prototype, build: 1.
#   - Every commit that touches a prototype skill bumps its build number.
#   - Past NUDGE_THRESHOLD builds, status prints a nudge telling the operator
#     to define the end of prototyping or promote the skill. The invoking
#     agent surfaces that line; it is observable, never silent.
#   - Only the operator promotes: promote clears the counter. No expiry
#     dates, no auto-demotion, no name-only triggers.

NUDGE_THRESHOLD=100

CMD=""
SKILL_PATH=""

usage() {
  echo "Usage: lifecycle.sh <status|bump|promote> --skill-path <skill-dir>" >&2
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    status|bump|promote) CMD="$1"; shift ;;
    --skill-path)        SKILL_PATH="$2"; shift 2 ;;
    -h|--help)           usage; exit 0 ;;
    *)                   echo "ERROR: unknown argument '$1'" >&2; usage; exit 1 ;;
  esac
done

if [[ -z "$CMD" ]]; then
  echo "ERROR: subcommand is required (status|bump|promote)" >&2
  usage
  exit 1
fi

if [[ -z "$SKILL_PATH" ]]; then
  echo "ERROR: --skill-path is required (path to the skill being engineered)" >&2
  exit 1
fi

SKILL_MD="$SKILL_PATH/SKILL.md"
if [[ ! -f "$SKILL_MD" ]]; then
  echo "ERROR: no SKILL.md at $SKILL_MD — a lifecycle applies only to a skill" >&2
  exit 1
fi

# fm_field <key> — prints the frontmatter value for <key>, empty if absent.
# Exit 4 (via END) when the frontmatter block never closes: fail loud,
# never coerce an unclosed block into a value.
fm_field() {
  local key="$1"
  awk -v key="$key" '
    BEGIN { infm = 0; closed = 0 }
    NR == 1 && $0 == "---" { infm = 1; next }
    infm && $0 == "---" { closed = 1; exit }
    infm && $0 ~ ("^" key ":([[:space:]]|$)") {
      closed = 1
      sub("^" key ":[[:space:]]*", "")
      print
      exit
    }
    END { if (infm && !closed) exit 4 }
  ' "$SKILL_MD"
}

# fm_edit <key> <set|delete> [value] — rewrites one frontmatter key in place.
# The edit is bounded by the frontmatter block; nothing outside it changes.
fm_edit() {
  local key="$1" action="$2" value="${3:-}"
  local tmp="$SKILL_MD.new.$$"
  awk -v key="$key" -v action="$action" -v val="$value" '
    BEGIN { infm = 0; done = 0 }
    NR == 1 && $0 == "---" { infm = 1; print; next }
    infm && !done && $0 == "---" {
      if (action == "set") print key ": " val
      done = 1; infm = 0; print; next
    }
    infm && $0 ~ ("^" key ":([[:space:]]|$)") {
      if (!done) {
        if (action == "set") print key ": " val
        done = 1
      }
      next
    }
    { print }
  ' "$SKILL_MD" > "$tmp" && mv "$tmp" "$SKILL_MD"
}

# read_fm <key> — fm_field with loud failure on a malformed block.
read_fm() {
  local key="$1" out
  out="$(fm_field "$key")" || { echo "ERROR: malformed frontmatter in $SKILL_MD (unclosed block)" >&2; exit 1; }
  printf '%s\n' "$out"
}

read_mode() {
  local mode
  mode="$(read_fm mode)"
  [[ -z "$mode" ]] && mode="standard"
  printf '%s\n' "$mode"
}

require_prototype() { # $1 = subcommand calling this
  local mode
  mode="$(read_mode)"
  if [[ "$mode" != "prototype" ]]; then
    echo "ERROR: $1 applies only to prototype skills; this skill reports mode: $mode" >&2
    exit 1
  fi
}

read_build() { # loud on a missing or malformed build value; no defaults, no coercion
  local build
  build="$(read_fm build)"
  if [[ -z "$build" ]]; then
    echo "ERROR: no build number in $SKILL_MD — a prototype skill carries 'build: <int>' in its frontmatter" >&2
    exit 1
  fi
  if ! [[ "$build" =~ ^[0-9]+$ ]] || [[ "$build" -le 0 ]]; then
    echo "ERROR: build value in $SKILL_MD is not a positive integer: '$build'" >&2
    exit 1
  fi
  printf '%s\n' "$build"
}

case "$CMD" in
  status)
    mode="$(read_mode)"
    if [[ "$mode" != "prototype" ]]; then
      echo "mode: $mode (not a prototype skill — no build counter, no nudge)"
      exit 0
    fi
    build="$(read_build)"
    echo "mode: prototype"
    echo "build: $build"
    if [[ "$build" -gt "$NUDGE_THRESHOLD" ]]; then
      echo "PROTOTYPE NUDGE: build $build is past $NUDGE_THRESHOLD. Ask the operator to define the end of the prototyping phase, or promote this skill out of prototype mode (lifecycle.sh promote --skill-path $SKILL_PATH)."
    fi
    ;;
  bump)
    require_prototype bump
    current="$(read_fm build)"
    if [[ -z "$current" ]]; then
      fm_edit build set 1
      echo "build: (none) -> 1"
    else
      if ! [[ "$current" =~ ^[0-9]+$ ]] || [[ "$current" -le 0 ]]; then
        echo "ERROR: build value in $SKILL_MD is not a positive integer: '$current'" >&2
        exit 1
      fi
      next=$((current + 1))
      fm_edit build set "$next"
      echo "build: $current -> $next"
    fi
    ;;
  promote)
    require_prototype promote
    fm_edit mode delete
    fm_edit build delete
    echo "promoted: $SKILL_PATH leaves the prototype tier; the build counter is cleared. Only the operator requests this; there is no expiry and no auto-demotion."
    ;;
  *)
    echo "ERROR: unknown subcommand '$CMD'" >&2
    usage
    exit 1
    ;;
esac
