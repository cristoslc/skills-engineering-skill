#!/usr/bin/env bash
# test-lifecycle.sh — Acceptance tests for skills-engineering lifecycle.sh (prototype tier)
#
# Decision dl-20261208T183615-58ef: the prototype carveout. The build counter
# and the threshold nudge live in lifecycle.sh and nowhere else. These tests
# pin the mechanics: a build at 101 nudges, one at 99 does not, promotion
# clears the counter, and malformed input fails loudly.
#
# Usage: bash skills/skills-engineering/tests/test-lifecycle.sh

set +e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIFECYCLE_SCRIPT="$(cd "$SCRIPT_DIR/.." && pwd)/scripts/lifecycle.sh"
TMPDIR="$(mktemp -d)"
cleanup() { rm -rf "$TMPDIR"; }
trap cleanup EXIT

PASS=0
FAIL=0

pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $1 — $2"; FAIL=$((FAIL + 1)); }

# make_skill <dir> <mode|none> <build|none> — writes a fixture SKILL.md
make_skill() {
  mkdir -p "$1"
  {
    echo "---"
    echo "name: $(basename "$1")"
    echo "description: fixture skill"
    [[ "$2" != "none" ]] && echo "mode: $2"
    [[ "$3" != "none" ]] && echo "build: $3"
    echo "---"
    echo ""
    echo "# fixture"
  } > "$1/SKILL.md"
}

echo "=== lifecycle.sh Acceptance Tests (prototype tier) ==="
echo "Script: $LIFECYCLE_SCRIPT"
echo ""

# ---- Documented invocation ----

echo "--- AC0: the documented invocation runs without bash ---"
make_skill "$TMPDIR/ac0-skill" prototype 5
output=$("$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/ac0-skill" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC0: script is executable"
else
  fail "AC0: documented invocation" "exit=$status output=$output"
fi

# ---- Argument validation ----

echo "--- AC1: missing subcommand exits 1 and lists valid subcommands ---"
output=$(bash "$LIFECYCLE_SCRIPT" --skill-path /tmp/fake 2>&1)
status=$?
if [[ $status -eq 1 ]]; then
  pass "AC1: exit 1 for missing subcommand"
else
  fail "AC1: exit code" "expected 1, got $status"
fi
if echo "$output" | grep -q 'status|bump|promote'; then
  pass "AC1: usage lists valid subcommands"
else
  fail "AC1: usage" "output=$output"
fi

echo ""
echo "--- AC2: missing --skill-path exits 1 with error ---"
output=$(bash "$LIFECYCLE_SCRIPT" status 2>&1)
status=$?
if [[ $status -eq 1 ]]; then
  pass "AC2: exit 1 for missing --skill-path"
else
  fail "AC2: exit code" "expected 1, got $status"
fi
if echo "$output" | grep -q 'skill-path is required'; then
  pass "AC2: error message mentions skill-path is required"
else
  fail "AC2: error message" "output=$output"
fi

# ---- Failure paths (mandatory per test suite standards) ----

echo ""
echo "--- AC3: status on a directory without SKILL.md exits 1 ---"
mkdir -p "$TMPDIR/empty-skill"
output=$(bash "$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/empty-skill" 2>&1)
status=$?
if [[ $status -eq 1 ]]; then
  pass "AC3: exit 1 for missing SKILL.md"
else
  fail "AC3: exit code" "expected 1, got $status"
fi
if echo "$output" | grep -q 'SKILL.md'; then
  pass "AC3: error message mentions SKILL.md"
else
  fail "AC3: error message" "output=$output"
fi

echo ""
echo "--- AC4: malformed frontmatter (never closed) exits 1 ---"
mkdir -p "$TMPDIR/unclosed"
{
  echo "---"
  echo "name: unclosed"
  echo "mode: prototype"
} > "$TMPDIR/unclosed/SKILL.md"
output=$(bash "$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/unclosed" 2>&1)
status=$?
if [[ $status -eq 1 ]]; then
  pass "AC4: exit 1 for unclosed frontmatter block"
else
  fail "AC4: exit code" "expected 1, got $status"
fi

# ---- status ----

echo ""
echo "--- AC5: status on a non-prototype skill reports standard mode, no nudge ---"
make_skill "$TMPDIR/standard" none none
output=$(bash "$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/standard" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC5: status on standard skill exits 0"
else
  fail "AC5: exit code" "expected 0, got $status"
fi
if echo "$output" | grep -qi 'not.*prototype\|standard'; then
  pass "AC5: standard mode reported"
else
  fail "AC5: mode" "output=$output"
fi
if echo "$output" | grep -q 'PROTOTYPE NUDGE'; then
  fail "AC5: nudge" "must not appear for a non-prototype skill"
else
  pass "AC5: no nudge for a non-prototype skill"
fi

echo ""
echo "--- AC6: status at build 99 reports mode and build, no nudge ---"
make_skill "$TMPDIR/b99" prototype 99
output=$(bash "$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/b99" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC6: status at build 99 exits 0"
else
  fail "AC6: exit code" "expected 0, got $status"
fi
if echo "$output" | grep -q 'mode: prototype'; then
  pass "AC6: mode reported"
else
  fail "AC6: mode" "output=$output"
fi
if echo "$output" | grep -q 'build: 99'; then
  pass "AC6: build reported"
else
  fail "AC6: build" "output=$output"
fi
if echo "$output" | grep -q 'PROTOTYPE NUDGE'; then
  fail "AC6: nudge" "build 99 must not nudge"
else
  pass "AC6: no nudge at build 99"
fi

echo ""
echo "--- AC7: status at build 100 does not nudge (100 does not pass 100) ---"
make_skill "$TMPDIR/b100" prototype 100
output=$(bash "$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/b100" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC7: status at build 100 exits 0"
else
  fail "AC7: exit code" "expected 0, got $status"
fi
if echo "$output" | grep -q 'PROTOTYPE NUDGE'; then
  fail "AC7: nudge" "build 100 must not nudge"
else
  pass "AC7: no nudge at build 100"
fi

echo ""
echo "--- AC8: status at build 101 nudges with the operator-facing action ---"
make_skill "$TMPDIR/b101" prototype 101
output=$(bash "$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/b101" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC8: status at build 101 exits 0"
else
  fail "AC8: exit code" "expected 0, got $status"
fi
if echo "$output" | grep -q 'PROTOTYPE NUDGE'; then
  pass "AC8: nudge line present"
else
  fail "AC8: nudge" "build 101 must nudge: output=$output"
fi
if echo "$output" | grep -q 'build 101 is past 100'; then
  pass "AC8: nudge names the build and the threshold"
else
  fail "AC8: build/threshold" "output=$output"
fi
if echo "$output" | grep -q 'define the end' && echo "$output" | grep -q 'promote'; then
  pass "AC8: nudge offers both operator actions"
else
  fail "AC8: actions" "output=$output"
fi

# ---- bump ----

echo ""
echo "--- AC9: bump increments the build number ---"
make_skill "$TMPDIR/grow" prototype 1
output=$(bash "$LIFECYCLE_SCRIPT" bump --skill-path "$TMPDIR/grow" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC9: bump exits 0"
else
  fail "AC9: exit code" "expected 0, got $status"
fi
if grep -q '^build: 2$' "$TMPDIR/grow/SKILL.md"; then
  pass "AC9: build 1 becomes 2 in the frontmatter"
else
  fail "AC9: frontmatter" "$(sed -n '1,8p' "$TMPDIR/grow/SKILL.md" | tr '\n' ' ')"
fi
if echo "$output" | grep -q 'build: 1 -> 2'; then
  pass "AC9: bump reports the increment"
else
  fail "AC9: report" "output=$output"
fi

echo ""
echo "--- AC10: bump on a prototype skill missing a build sets it to 1 ---"
make_skill "$TMPDIR/nobuild" prototype none
output=$(bash "$LIFECYCLE_SCRIPT" bump --skill-path "$TMPDIR/nobuild" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC10: bump without build exits 0"
else
  fail "AC10: exit code" "expected 0, got $status"
fi
if grep -q '^build: 1$' "$TMPDIR/nobuild/SKILL.md"; then
  pass "AC10: build initialized to 1"
else
  fail "AC10: frontmatter" "$(sed -n '1,8p' "$TMPDIR/nobuild/SKILL.md" | tr '\n' ' ')"
fi

echo ""
echo "--- AC11: bump on a non-prototype skill fails loudly ---"
make_skill "$TMPDIR/standard2" none none
output=$(bash "$LIFECYCLE_SCRIPT" bump --skill-path "$TMPDIR/standard2" 2>&1)
status=$?
if [[ $status -eq 1 ]]; then
  pass "AC11: bump on a standard skill exits 1"
else
  fail "AC11: exit code" "expected 1, got $status"
fi
if echo "$output" | grep -q 'prototype'; then
  pass "AC11: error explains only prototype skills bump"
else
  fail "AC11: error message" "output=$output"
fi

echo ""
echo "--- AC12: bump with a malformed build value fails loudly, nothing written ---"
make_skill "$TMPDIR/badbuild" prototype abc
output=$(bash "$LIFECYCLE_SCRIPT" bump --skill-path "$TMPDIR/badbuild" 2>&1)
status=$?
if [[ $status -eq 1 ]]; then
  pass "AC12: malformed build exits 1"
else
  fail "AC12: exit code" "expected 1, got $status"
fi
if grep -q '^build: abd$\|^build: abc1$\|^build: 1$' "$TMPDIR/badbuild/SKILL.md"; then
  fail "AC12: coercion" "malformed value was modified or coerced"
else
  pass "AC12: malformed value left untouched"
fi
if echo "$output" | grep -q 'build'; then
  pass "AC12: error names the build field"
else
  fail "AC12: error message" "output=$output"
fi

# ---- promote ----

echo ""
echo "--- AC13: promote clears the counter and removes prototype mode ---"
make_skill "$TMPDIR/promo" prototype 42
output=$(bash "$LIFECYCLE_SCRIPT" promote --skill-path "$TMPDIR/promo" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC13: promote exits 0"
else
  fail "AC13: exit code" "expected 0, got $status"
fi
if grep -q '^mode: prototype$' "$TMPDIR/promo/SKILL.md" || grep -q '^build: ' "$TMPDIR/promo/SKILL.md"; then
  fail "AC13: frontmatter" "mode or build survived promotion"
else
  pass "AC13: mode and build removed from the frontmatter"
fi
if echo "$output" | grep -qi 'promot'; then
  pass "AC13: promotion reported"
else
  fail "AC13: report" "output=$output"
fi

echo ""
echo "--- AC14: status after promotion reports a standard skill, no nudge ---"
output=$(bash "$LIFECYCLE_SCRIPT" status --skill-path "$TMPDIR/promo" 2>&1)
status=$?
if [[ $status -eq 0 ]]; then
  pass "AC14: status after promote exits 0"
else
  fail "AC14: exit code" "expected 0, got $status"
fi
if echo "$output" | grep -q 'PROTOTYPE NUDGE' || echo "$output" | grep -q 'mode: prototype'; then
  fail "AC14: mode" "promoted skill still reports prototype: $output"
else
  pass "AC14: promoted skill no longer reports prototype"
fi

echo ""
echo "--- AC15: promote on a non-prototype skill fails loudly ---"
output=$(bash "$LIFECYCLE_SCRIPT" promote --skill-path "$TMPDIR/standard" 2>&1)
status=$?
if [[ $status -eq 1 ]]; then
  pass "AC15: promote on a standard skill exits 1"
else
  fail "AC15: exit code" "expected 1, got $status"
fi
if echo "$output" | grep -q 'prototype'; then
  pass "AC15: error explains only prototype skills can be promoted"
else
  fail "AC15: error message" "output=$output"
fi

# ---- Summary ----

echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="
[[ $FAIL -eq 0 ]] && exit 0 || exit 1
