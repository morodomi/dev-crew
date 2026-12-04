#!/bin/bash
# test-codex-session-isolation.sh - Verify Codex session isolation with Cycle ID-based binding (#55)
# TC-01: Cycle doc template has codex_session_id in frontmatter
# TC-02: sync-plan.md Frontmatter Initialization has codex_session_id
# TC-03: orchestrate/reference.md Session Management mentions codex_session_id
# TC-10: CLAUDE.md records codex_session_id
# TC-11: reference.md has Session Management section
#
# 旧 TC-04・TC-08・TC-09（reference.md の Session Management と両 REVIEW 節の「resume しない」）は
# tests/test-adversarial-review.sh の TC-09e・TC-07b に一本化した（REVIEW の契約の重複を外す、#270）

set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

echo "=== Codex Session Isolation Tests (#55) ==="

# TC-01: Cycle doc template has codex_session_id in frontmatter
echo ""
echo "TC-01: Cycle doc template has codex_session_id in frontmatter"
if grep -q 'codex_session_id' "$BASE_DIR/skills/spec/templates/cycle.md"; then
  pass "cycle.md template has codex_session_id"
else
  fail "cycle.md template missing codex_session_id"
fi

# TC-02: sync-plan.md Frontmatter Initialization has codex_session_id
echo ""
echo "TC-02: sync-plan.md Frontmatter Initialization has codex_session_id"
if grep -q 'codex_session_id' "$BASE_DIR/agents/sync-plan.md"; then
  pass "sync-plan.md has codex_session_id"
else
  fail "sync-plan.md missing codex_session_id"
fi

# TC-03: orchestrate/reference.md Session Management mentions codex_session_id
echo ""
echo "TC-03: orchestrate/reference.md Session Management mentions codex_session_id"
session_section=$(sed -n '/^## Session Management/,/^## /p' "$BASE_DIR/skills/orchestrate/reference.md" | sed '$d')
if echo "$session_section" | grep -q 'codex_session_id'; then
  pass "Session Management mentions codex_session_id"
else
  fail "Session Management does not mention codex_session_id"
fi

# TC-10: CLAUDE.md records codex_session_id
echo ""
echo "TC-10: CLAUDE.md records codex_session_id"
if grep -q 'codex_session_id' "$BASE_DIR/CLAUDE.md"; then
  pass "CLAUDE.md records codex_session_id"
else
  fail "CLAUDE.md missing codex_session_id"
fi

# TC-11: reference.md has Session Management section
echo ""
echo "TC-11: reference.md has Session Management section"
if grep -q '## Session Management' "$BASE_DIR/skills/orchestrate/reference.md"; then
  pass "reference.md has Session Management section"
else
  fail "reference.md missing Session Management section"
fi

# Summary
echo ""
echo "=== Summary ==="
echo "PASS: $PASS / FAIL: $FAIL / TOTAL: $((PASS + FAIL))"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
