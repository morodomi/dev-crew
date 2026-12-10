#!/bin/bash
# test-subagent-task-delegation.sh - Task() delegation validation
# TC-04, TC-05, TC-07 ~ TC-09
#
# 旧 TC-01〜03（各フェーズに「MUST: Task() で委譲すること」の文字列）と旧 TC-06（PdM の直接実行の禁止）は外した。
# 委譲は任意になった（PdM が Cycle doc・テスト・実装を直接書いてよい）。義務の文面を固定するテストは置き換えない。
# REVIEW を実装と別の文脈で行うこと（TC-05）と、委譲に失敗したときの手当て（TC-07）は残す。

set -euo pipefail

# Constants
BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET_FILE="$BASE_DIR/skills/orchestrate/steps-subagent.md"

# Test result counters
PASS=0
FAIL=0

# Test result helpers
pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

# Extract section content between two markdown headings
# Usage: extract_section "file" "start_heading" "end_heading"
# start_heading/end_heading are grep patterns for ### level headings
extract_section() {
  local file="$1"
  local start="$2"
  local end="$3"
  sed -n "/^### ${start}/,/^### ${end}/p" "$file" | sed '$d'
}

# Extract content between two ## level headings
# Usage: extract_block "file" "start_heading" "end_heading"
extract_block() {
  local file="$1"
  local start="$2"
  local end="$3"
  sed -n "/^## ${start}/,/^## ${end}/p" "$file" | sed '$d'
}

# Early guard: target file must exist
if [ ! -f "$TARGET_FILE" ]; then
  echo "FATAL: steps-subagent.md not found at $TARGET_FILE"
  exit 1
fi

echo "=== Subagent Task() Delegation Enforcement Tests ==="

########################################
# REFACTOR delegation (Layer 2)
########################################

echo ""
echo "--- REFACTOR Delegation (Layer 2) ---"

# TC-04: REFACTOR section references refactor skill
echo ""
echo "TC-04: REFACTOR section references Skill(refactor)"
if grep -q "Skill(dev-crew:refactor)" "$TARGET_FILE"; then
  pass "REFACTOR section references Skill(refactor)"
else
  fail "REFACTOR section missing Skill(refactor) reference"
fi

########################################
# REVIEW Exception (Layer 2)
########################################

echo ""
echo "--- REVIEW Exception (Layer 2) ---"

# TC-05: REVIEW は Skill() を直接呼ばず、Task() で adversarial-reviewer / green-worker に委譲する
# （旧: review 内部で subagent 化済みのため Skill() 直接呼び出しが正しい、という例外注記）
echo ""
echo "TC-05: REVIEW section delegates via Task() and has no review Skill() invocation"
REVIEW_SECTION=$(extract_section "$TARGET_FILE" "REVIEW" "Phase Summary")
if echo "$REVIEW_SECTION" | grep -qF 'Task(subagent_type: "dev-crew:adversarial-reviewer"' && \
   echo "$REVIEW_SECTION" | grep -qF 'Task(subagent_type: "dev-crew:green-worker"' && \
   ! echo "$REVIEW_SECTION" | grep -qE 'Skill\(dev-crew:review'; then
  pass "REVIEW section delegates via Task()"
else
  fail "REVIEW section does not delegate via Task() (or still calls Skill(dev-crew:review))"
fi

########################################
# Fallback Constraint (Layer 1)
########################################

echo ""
echo "--- Fallback Constraint (Layer 1) ---"

# TC-07: Fallback section references Task() spawn errors
echo ""
echo "TC-07: Fallback section references Task() spawn errors"
FALLBACK_SECTION=$(sed -n '/^## Fallback/,$p' "$TARGET_FILE")
if echo "$FALLBACK_SECTION" | grep -qE "Task\(\).*失敗|spawn.*エラー|タイムアウト"; then
  pass "Fallback section references Task() spawn errors"
else
  fail "Fallback section missing Task() spawn error reference"
fi

########################################
# PdM Pre-Flight Check (Layer 3)
########################################

echo ""
echo "--- PdM Pre-Flight Check (Layer 3) ---"

# TC-08: Pre-Flight Check exists in Block 1
echo ""
echo "TC-08: Pre-Flight Check exists in Block 1"
BLOCK1_CONTENT=$(extract_block "$TARGET_FILE" "Block 1" "Block 2")
if echo "$BLOCK1_CONTENT" | grep -q "Pre-Flight Check"; then
  pass "Block 1 has Pre-Flight Check"
else
  fail "Block 1 missing Pre-Flight Check"
fi

# TC-09: Pre-Flight Check exists in Block 2
echo ""
echo "TC-09: Pre-Flight Check exists in Block 2"
BLOCK2_CONTENT=$(extract_block "$TARGET_FILE" "Block 2" "Block 3")
if echo "$BLOCK2_CONTENT" | grep -q "Pre-Flight Check"; then
  pass "Block 2 has Pre-Flight Check"
else
  fail "Block 2 missing Pre-Flight Check"
fi

# Summary
echo ""
echo "=== Summary ==="
echo "PASS: $PASS / FAIL: $FAIL / TOTAL: $((PASS + FAIL))"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
