#!/bin/bash
# test-rule-docs.sh - 残っている rule の文書と、それを指す skill の文書の契約
# 旧 tests/test-codify-rule-docs.sh のうち、R3a（docs/cycles/20261217_1038_r3a-rules-trim.md）で
# 削った rule を固定していた TC を除いて引き継いだ。TC の番号は旧ファイルのまま（欠番は削った TC）

set -uo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

RULES_DIR="$BASE_DIR/rules"
SKILL_MAKER_REF="$BASE_DIR/skills/skill-maker/reference.md"

echo "=== rule docs Tests ==="

# TC-03: rules/agent-prompts.md exists + H1 + 出典 section with >= 1 reference
echo ""
echo "TC-03: rules/agent-prompts.md exists + H1 + 出典 section (>= 1 ref)"
FILE="$RULES_DIR/agent-prompts.md"
if [ ! -f "$FILE" ]; then
  fail "TC-03: rules/agent-prompts.md does not exist"
else
  has_h1=$(grep -cE "^# " "$FILE" || true)
  has_source=$(grep -cE "^## (出典|Source)" "$FILE" || true)
  if [ "$has_h1" -ge 1 ] && [ "$has_source" -ge 1 ]; then
    pass "TC-03: rules/agent-prompts.md exists + H1 + 出典 section"
  elif [ "$has_h1" -lt 1 ]; then
    fail "TC-03: rules/agent-prompts.md missing H1 title"
  else
    fail "TC-03: rules/agent-prompts.md missing '## 出典' or '## Source' section"
  fi
fi

# TC-05: rules/review-triage.md exists + H1 + 出典 section with >= 1 reference
echo ""
echo "TC-05: rules/review-triage.md exists + H1 + 出典 section (>= 1 ref)"
FILE="$RULES_DIR/review-triage.md"
if [ ! -f "$FILE" ]; then
  fail "TC-05: rules/review-triage.md does not exist"
else
  has_h1=$(grep -cE "^# " "$FILE" || true)
  has_source=$(grep -cE "^## (出典|Source)" "$FILE" || true)
  if [ "$has_h1" -ge 1 ] && [ "$has_source" -ge 1 ]; then
    pass "TC-05: rules/review-triage.md exists + H1 + 出典 section"
  elif [ "$has_h1" -lt 1 ]; then
    fail "TC-05: rules/review-triage.md missing H1 title"
  else
    fail "TC-05: rules/review-triage.md missing '## 出典' or '## Source' section"
  fi
fi

# TC-06: rules/doc-mutations.md exists + H1 + 出典 section with >= 1 reference
echo ""
echo "TC-06: rules/doc-mutations.md exists + H1 + 出典 section (>= 1 ref)"
FILE="$RULES_DIR/doc-mutations.md"
if [ ! -f "$FILE" ]; then
  fail "TC-06: rules/doc-mutations.md does not exist"
else
  has_h1=$(grep -cE "^# " "$FILE" || true)
  has_source=$(grep -cE "^## (出典|Source)" "$FILE" || true)
  if [ "$has_h1" -ge 1 ] && [ "$has_source" -ge 1 ]; then
    pass "TC-06: rules/doc-mutations.md exists + H1 + 出典 section"
  elif [ "$has_h1" -lt 1 ]; then
    fail "TC-06: rules/doc-mutations.md missing H1 title"
  else
    fail "TC-06: rules/doc-mutations.md missing '## 出典' or '## Source' section"
  fi
fi

# TC-07: rules/skill-authoring.md exists + H1 + "100 行" description + "exit contract" description
echo ""
echo "TC-07: rules/skill-authoring.md exists + H1 + '100 行' or 'line limit' + 'exit contract' (case-insensitive)"
FILE="$RULES_DIR/skill-authoring.md"
if [ ! -f "$FILE" ]; then
  fail "TC-07: rules/skill-authoring.md does not exist"
else
  has_h1=$(grep -cE "^# " "$FILE" || true)
  # Check for either Japanese "100 行" or English "line limit / 100-line" wording (mutually exclusive via if/elif to avoid concatenating both grep counts)
  if grep -qF "100 行" "$FILE"; then
    has_100line=1
  elif grep -qiE "100.line|line.limit|100-line" "$FILE"; then
    has_100line=1
  else
    has_100line=0
  fi
  has_exit_contract=$(grep -ciE "exit contract" "$FILE" || true)
  if [ "$has_h1" -ge 1 ] && [ "$has_100line" -ge 1 ] && [ "$has_exit_contract" -ge 1 ]; then
    pass "TC-07: rules/skill-authoring.md exists + H1 + 100-line limit + exit contract"
  elif [ "$has_h1" -lt 1 ]; then
    fail "TC-07: rules/skill-authoring.md missing H1 title"
  elif [ "$has_100line" -lt 1 ]; then
    fail "TC-07: rules/skill-authoring.md missing '100 行' / 'line limit' / '100-line' description"
  else
    fail "TC-07: rules/skill-authoring.md missing 'exit contract' description (case-insensitive)"
  fi
fi

# TC-08: All 4 rule files size >= 200 bytes
echo ""
echo "TC-08: All 4 rule files size >= 200 bytes"
TC08_PASS=true
for fname in \
  "agent-prompts.md" \
  "review-triage.md" \
  "doc-mutations.md" \
  "skill-authoring.md"
do
  fpath="$RULES_DIR/$fname"
  if [ ! -f "$fpath" ]; then
    fail "TC-08: rules/$fname does not exist (cannot check size)"
    TC08_PASS=false
  else
    size=$(wc -c < "$fpath" | tr -d ' ')
    if [ "$size" -ge 200 ]; then
      : # ok
    else
      fail "TC-08: rules/$fname is too small ($size bytes, need >= 200)"
      TC08_PASS=false
    fi
  fi
done
if [ "$TC08_PASS" = "true" ]; then
  pass "TC-08: All 4 rule files are >= 200 bytes"
fi

# TC-09: skills/skill-maker/reference.md Validation Checklist contains "Exit Contract"
echo ""
echo "TC-09: skills/skill-maker/reference.md Validation Checklist has 'Exit Contract'"
if [ ! -f "$SKILL_MAKER_REF" ]; then
  fail "TC-09: skills/skill-maker/reference.md does not exist"
else
  has_exit_contract=$(grep -ciE "Exit Contract" "$SKILL_MAKER_REF" || true)
  if [ "$has_exit_contract" -ge 1 ]; then
    pass "TC-09: skills/skill-maker/reference.md contains 'Exit Contract'"
  else
    fail "TC-09: skills/skill-maker/reference.md does NOT contain 'Exit Contract'"
  fi
fi

# TC-10: skills/skill-maker/reference.md contains cross-link to rules/skill-authoring.md
echo ""
echo "TC-10: skills/skill-maker/reference.md contains cross-link 'skill-authoring'"
if [ ! -f "$SKILL_MAKER_REF" ]; then
  fail "TC-10: skills/skill-maker/reference.md does not exist"
else
  has_crosslink=$(grep -cF "skill-authoring" "$SKILL_MAKER_REF" || true)
  if [ "$has_crosslink" -ge 1 ]; then
    pass "TC-10: skills/skill-maker/reference.md contains 'skill-authoring' cross-link"
  else
    fail "TC-10: skills/skill-maker/reference.md does NOT contain 'skill-authoring' cross-link"
  fi
fi

# Section-specific grep: extract content under a given H2 heading until next H2.
# Usage: section_grep <file> <heading_prefix (fixed-string)> <pattern> → emits matching lines.
section_grep() {
  local file="$1"
  local heading="$2"
  local pattern="$3"
  awk -v h="$heading" '
    index($0, "## " h) == 1 {in_sec=1; next}
    in_sec && /^## /{in_sec=0}
    in_sec
  ' "$file" | grep -cF "$pattern" || true
}

# Plan File Template region grep (fence-aware). The template lives inside a fenced
# ```markdown block that itself contains nested '## ' lines (## TDD Context, ## Recall,
# ## Plan Review Record, ## Post-Approve Action), so section_grep's naive H2 termination
# cannot be reused here. Capture from the "## Plan File Template" heading through the
# fenced body and trailing prose, stopping at the next real (out-of-fence) H2.
# Usage: plan_template_grep <file> <pattern> → emits match count.
plan_template_grep() {
  local file="$1"
  local pattern="$2"
  awk '
    index($0, "## Plan File Template") == 1 {cap=1; next}
    cap {
      if ($0 ~ /^```/) {infence = !infence; print; next}
      if (!infence && $0 ~ /^## /) {exit}
      print
    }
  ' "$file" | grep -cF -- "$pattern" || true
}

# Plan File Template — emit ONLY the fenced '- override:' field line (first match).
# Used to prove the fenced template value is empty (no gate-regex forgery path).
# Usage: plan_template_fence_override <file> → prints the fenced override line (may be empty).
plan_template_fence_override() {
  awk '
    index($0, "## Plan File Template") == 1 {cap=1; next}
    cap {
      if ($0 ~ /^```/) {infence = !infence; next}
      if (!infence && $0 ~ /^## /) {exit}
      if (infence && index($0, "- override:") == 1) {print; exit}
    }
  ' "$1"
}

# Plan File Template — emit ONLY the fence-EXTERNAL prose lines of the section.
# Used to assert the evidence-requirement note lives outside the fenced template.
# Usage: plan_template_prose <file> <pattern> → emits match count.
plan_template_prose() {
  awk '
    index($0, "## Plan File Template") == 1 {cap=1; next}
    cap {
      if ($0 ~ /^```/) {infence = !infence; next}
      if (!infence && $0 ~ /^## /) {exit}
      if (!infence) print
    }
  ' "$1" | grep -cF -- "$2" || true
}

# TC-13: rules/doc-mutations.md — SSOT 即時同期 section に "collateral fix" + "即時更新"、出典 に "20260422_1313"
echo ""
echo "TC-13: rules/doc-mutations.md has 'collateral fix'+'即時更新' in SSOT 即時同期 section + '20260422_1313' in 出典"
FILE="$RULES_DIR/doc-mutations.md"
if [ ! -f "$FILE" ]; then
  fail "TC-13: rules/doc-mutations.md does not exist"
else
  count_collateral=$(section_grep "$FILE" "SSOT 即時同期" "collateral fix")
  count_soku=$(section_grep "$FILE" "SSOT 即時同期" "即時更新")
  count_cycle1313=$(section_grep "$FILE" "出典" "20260422_1313")
  if [ "$count_collateral" -ge 1 ] && [ "$count_soku" -ge 1 ] && [ "$count_cycle1313" -ge 1 ]; then
    pass "TC-13: doc-mutations.md SSOT 即時同期 has collateral fix + 即時更新 + 出典 has 20260422_1313"
  elif [ "$count_collateral" -lt 1 ]; then
    fail "TC-13: doc-mutations.md SSOT 即時同期 section missing 'collateral fix'"
  elif [ "$count_soku" -lt 1 ]; then
    fail "TC-13: doc-mutations.md SSOT 即時同期 section missing '即時更新'"
  else
    fail "TC-13: doc-mutations.md 出典 section missing '20260422_1313' reference"
  fi
fi

# TC-14: rules/doc-mutations.md — Cycle 参照 format section に "full filename" + "cycle_id"、出典 に "20260422_1313"
echo ""
echo "TC-14: rules/doc-mutations.md has 'full filename'+'cycle_id' in Cycle 参照 format section + '20260422_1313' in 出典"
FILE="$RULES_DIR/doc-mutations.md"
if [ ! -f "$FILE" ]; then
  fail "TC-14: rules/doc-mutations.md does not exist"
else
  count_full_filename=$(section_grep "$FILE" "Cycle 参照 format" "full filename")
  count_cycle_id=$(section_grep "$FILE" "Cycle 参照 format" "cycle_id")
  count_cycle1313=$(section_grep "$FILE" "出典" "20260422_1313")
  if [ "$count_full_filename" -ge 1 ] && [ "$count_cycle_id" -ge 1 ] && [ "$count_cycle1313" -ge 1 ]; then
    pass "TC-14: doc-mutations.md Cycle 参照 format has full filename + cycle_id + 出典 has 20260422_1313"
  elif [ "$count_full_filename" -lt 1 ]; then
    fail "TC-14: doc-mutations.md Cycle 参照 format section missing 'full filename'"
  elif [ "$count_cycle_id" -lt 1 ]; then
    fail "TC-14: doc-mutations.md Cycle 参照 format section missing 'cycle_id'"
  else
    fail "TC-14: doc-mutations.md 出典 section missing '20260422_1313' reference"
  fi
fi

# TC-15: rules/skill-authoring.md — Insight 引用の原則 section に "原文引用" + "generalize"、出典 に "20260422_1313"
echo ""
echo "TC-15: rules/skill-authoring.md has '原文引用'+'generalize' in Insight 引用の原則 section + '20260422_1313' in 出典"
FILE="$RULES_DIR/skill-authoring.md"
if [ ! -f "$FILE" ]; then
  fail "TC-15: rules/skill-authoring.md does not exist"
else
  count_genmon=$(section_grep "$FILE" "Insight 引用の原則" "原文引用")
  count_generalize=$(section_grep "$FILE" "Insight 引用の原則" "generalize")
  count_cycle1313=$(section_grep "$FILE" "出典" "20260422_1313")
  if [ "$count_genmon" -ge 1 ] && [ "$count_generalize" -ge 1 ] && [ "$count_cycle1313" -ge 1 ]; then
    pass "TC-15: skill-authoring.md Insight 引用の原則 has 原文引用 + generalize + 出典 has 20260422_1313"
  elif [ "$count_genmon" -lt 1 ]; then
    fail "TC-15: skill-authoring.md Insight 引用の原則 section missing '原文引用'"
  elif [ "$count_generalize" -lt 1 ]; then
    fail "TC-15: skill-authoring.md Insight 引用の原則 section missing 'generalize'"
  else
    fail "TC-15: skill-authoring.md 出典 section missing '20260422_1313' reference"
  fi
fi

# TC-16: skills/onboard/SKILL.md と reference.md 両方に "rules/*.md" glob 表記が存在 (forward direction 統一)
echo ""
echo "TC-16: skills/onboard/SKILL.md and reference.md each have 'rules/*.md' glob (forward direction)"
ONBOARD_SKILL="$BASE_DIR/skills/onboard/SKILL.md"
ONBOARD_REF="$BASE_DIR/skills/onboard/reference.md"
if [ ! -f "$ONBOARD_SKILL" ]; then
  fail "TC-16: skills/onboard/SKILL.md does not exist"
elif [ ! -f "$ONBOARD_REF" ]; then
  fail "TC-16: skills/onboard/reference.md does not exist"
else
  count_skill=$(grep -cF "rules/*.md" "$ONBOARD_SKILL" || true)
  count_ref=$(grep -cF "rules/*.md" "$ONBOARD_REF" || true)
  if [ "$count_skill" -ge 1 ] && [ "$count_ref" -ge 1 ]; then
    pass "TC-16: Both onboard/SKILL.md and reference.md contain 'rules/*.md' glob"
  elif [ "$count_skill" -lt 1 ]; then
    fail "TC-16: skills/onboard/SKILL.md missing 'rules/*.md' glob expression"
  else
    fail "TC-16: skills/onboard/reference.md missing 'rules/*.md' glob expression"
  fi
fi

# TC-17: skills/onboard/*.md に "git-safety, security, git-conventions" enumeration が存在しない (stale list 除去)
echo ""
echo "TC-17: skills/onboard/*.md has no 'git-safety, security, git-conventions' hardcoded enumeration"
ONBOARD_DIR="$BASE_DIR/skills/onboard"
count_stale=0
for f in "$ONBOARD_DIR"/*.md; do
  [ -e "$f" ] || continue
  n=$(grep -cE "git-safety, security, git-conventions" "$f" || true)
  count_stale=$((count_stale + n))
done
if [ "$count_stale" -eq 0 ]; then
  pass "TC-17: No hardcoded 'git-safety, security, git-conventions' enumeration in onboard/*.md"
else
  fail "TC-17: Found $count_stale occurrence(s) of stale enumeration 'git-safety, security, git-conventions' in onboard/*.md"
fi

# TC-18: skills/onboard/validation.md に "test -f .claude/rules/git-safety.md" と "test -f .claude/rules/security.md" の個別 assertion が除去済み
echo ""
echo "TC-18: skills/onboard/validation.md has no hardcoded 'test -f .claude/rules/git-safety.md' or 'test -f .claude/rules/security.md'"
VALIDATION_MD="$BASE_DIR/skills/onboard/validation.md"
if [ ! -f "$VALIDATION_MD" ]; then
  fail "TC-18: skills/onboard/validation.md does not exist"
else
  count_old_gitsafety=$(grep -cF "test -f .claude/rules/git-safety.md" "$VALIDATION_MD" || true)
  count_old_security=$(grep -cF "test -f .claude/rules/security.md" "$VALIDATION_MD" || true)
  if [ "$count_old_gitsafety" -eq 0 ] && [ "$count_old_security" -eq 0 ]; then
    pass "TC-18: validation.md has no hardcoded git-safety/security individual assertions"
  elif [ "$count_old_gitsafety" -gt 0 ]; then
    fail "TC-18: validation.md still has hardcoded 'test -f .claude/rules/git-safety.md' ($count_old_gitsafety occurrence(s))"
  else
    fail "TC-18: validation.md still has hardcoded 'test -f .claude/rules/security.md' ($count_old_security occurrence(s))"
  fi
fi

# TC-20: rules/integration-verification.md — 適用範囲 に「新 rule cycle」literal (0900-1 self-apply)
echo ""
echo "TC-20: rules/integration-verification.md 適用範囲 has '新 rule cycle' (0900-1)"
FILE="$RULES_DIR/integration-verification.md"
if [ ! -f "$FILE" ]; then
  fail "TC-20: rules/integration-verification.md does not exist"
else
  count=$(section_grep "$FILE" "適用範囲" "新 rule cycle")
  if [ "$count" -ge 1 ]; then
    pass "TC-20: 新 rule cycle literal in integration-verification.md 適用範囲"
  else
    fail "TC-20: missing '新 rule cycle' in integration-verification.md 適用範囲 (0900-1 未実装)"
  fi
fi

# TC-25: skills/review/SKILL.md — Workflow に「git status --short」literal (1119-3 repo-state pre-check)
echo ""
echo "TC-25: skills/review/SKILL.md Workflow has 'git status --short' (1119-3)"
REVIEW_SKILL="$BASE_DIR/skills/review/SKILL.md"
if [ ! -f "$REVIEW_SKILL" ]; then
  fail "TC-25: skills/review/SKILL.md does not exist"
else
  count=$(section_grep "$REVIEW_SKILL" "Workflow" "git status --short")
  if [ "$count" -ge 1 ]; then
    pass "TC-25: git status --short literal in skills/review/SKILL.md Workflow"
  else
    fail "TC-25: missing 'git status --short' in skills/review/SKILL.md Workflow (1119-3 未実装)"
  fi
fi

# TC-26: skills/codify-insight/reference.md — Recurrence-aware Pre-triage に「Reason-aware」literal (1119-4)
echo ""
echo "TC-26: skills/codify-insight/reference.md Recurrence-aware Pre-triage has 'Reason-aware' (1119-4)"
CODIFY_REF="$BASE_DIR/skills/codify-insight/reference.md"
if [ ! -f "$CODIFY_REF" ]; then
  fail "TC-26: skills/codify-insight/reference.md does not exist"
else
  count=$(section_grep "$CODIFY_REF" "Recurrence-aware Pre-triage" "Reason-aware")
  if [ "$count" -ge 1 ]; then
    pass "TC-26: Reason-aware literal in codify-insight/reference.md Recurrence-aware Pre-triage"
  else
    fail "TC-26: missing 'Reason-aware' in codify-insight/reference.md Recurrence-aware Pre-triage (1119-4 未実装)"
  fi
fi

# TC-36: rules/integration-verification.md — 適用範囲 (H2、H3「新 rule cycle への self-apply」を包含) に
# 「全成果物」「checklist 適用」+ 出典 に 20260703_1215
echo ""
echo "TC-36: rules/integration-verification.md 適用範囲 has '全成果物'+'checklist 適用' + 出典 has '20260703_1215'"
FILE="$RULES_DIR/integration-verification.md"
if [ ! -f "$FILE" ]; then
  fail "TC-36: rules/integration-verification.md does not exist"
else
  count_zenseika=$(section_grep "$FILE" "適用範囲" "全成果物")
  count_checklist=$(section_grep "$FILE" "適用範囲" "checklist 適用")
  count_cycle1215=$(section_grep "$FILE" "出典" "20260703_1215")
  if [ "$count_zenseika" -ge 1 ] && [ "$count_checklist" -ge 1 ] && [ "$count_cycle1215" -ge 1 ]; then
    pass "TC-36: integration-verification.md 適用範囲 has 全成果物 + checklist 適用 + 出典 has 20260703_1215"
  elif [ "$count_zenseika" -lt 1 ]; then
    fail "TC-36: integration-verification.md 適用範囲 section missing '全成果物'"
  elif [ "$count_checklist" -lt 1 ]; then
    fail "TC-36: integration-verification.md 適用範囲 section missing 'checklist 適用'"
  else
    fail "TC-36: integration-verification.md 出典 section missing '20260703_1215' reference"
  fi
fi

# TC-38: rules/doc-mutations.md — SSOT 即時同期 に「実行した主体」「Test List 遷移」+ 出典 に 20260703_1650
# TC-37 と同じ理由で、見出しの括弧付き補足部分は section_grep に渡さない
echo ""
echo "TC-38: rules/doc-mutations.md SSOT 即時同期 has '実行した主体'+'Test List 遷移' + 出典 has '20260703_1650'"
FILE="$RULES_DIR/doc-mutations.md"
if [ ! -f "$FILE" ]; then
  fail "TC-38: rules/doc-mutations.md does not exist"
else
  count_shutai=$(section_grep "$FILE" "SSOT 即時同期" "実行した主体")
  count_iko=$(section_grep "$FILE" "SSOT 即時同期" "Test List 遷移")
  count_cycle1650=$(section_grep "$FILE" "出典" "20260703_1650")
  if [ "$count_shutai" -ge 1 ] && [ "$count_iko" -ge 1 ] && [ "$count_cycle1650" -ge 1 ]; then
    pass "TC-38: doc-mutations.md SSOT 即時同期 has 実行した主体 + Test List 遷移 + 出典 has 20260703_1650"
  elif [ "$count_shutai" -lt 1 ]; then
    fail "TC-38: doc-mutations.md SSOT 即時同期 section missing '実行した主体'"
  elif [ "$count_iko" -lt 1 ]; then
    fail "TC-38: doc-mutations.md SSOT 即時同期 section missing 'Test List 遷移'"
  else
    fail "TC-38: doc-mutations.md 出典 section missing '20260703_1650' reference"
  fi
fi

# TC-39: rules/doc-mutations.md — 「Frontmatter 遷移の区間限定編集」に「全文一括置換」+ 出典 に 20260703_2035
echo ""
echo "TC-39: rules/doc-mutations.md Frontmatter 遷移の区間限定編集 has '全文一括置換' + 出典 has '20260703_2035'"
FILE="$RULES_DIR/doc-mutations.md"
if [ ! -f "$FILE" ]; then
  fail "TC-39: rules/doc-mutations.md does not exist"
else
  count_zenbun=$(section_grep "$FILE" "Frontmatter 遷移の区間限定編集" "全文一括置換")
  count_cycle2035=$(section_grep "$FILE" "出典" "20260703_2035")
  if [ "$count_zenbun" -ge 1 ] && [ "$count_cycle2035" -ge 1 ]; then
    pass "TC-39: doc-mutations.md Frontmatter 遷移の区間限定編集 has 全文一括置換 + 出典 has 20260703_2035"
  elif [ "$count_zenbun" -lt 1 ]; then
    fail "TC-39: doc-mutations.md Frontmatter 遷移の区間限定編集 section missing '全文一括置換' (cycle 20260703_2035 #1 未実装)"
  else
    fail "TC-39: doc-mutations.md 出典 section missing '20260703_2035' reference"
  fi
fi

# TC-46: rules/agent-prompts.md — 推奨 に「実測値で記録」「date "+%Y-%m-%d %H:%M"」+ 出典 に 20260706_1216
echo ""
echo 'TC-46: rules/agent-prompts.md 推奨 has 実測値で記録 + date "+%Y-%m-%d %H:%M" + 出典 has 20260706_1216'
FILE="$RULES_DIR/agent-prompts.md"
if [ ! -f "$FILE" ]; then
  fail "TC-46: rules/agent-prompts.md does not exist"
else
  count_jissoku=$(section_grep "$FILE" "推奨" "実測値で記録")
  count_dateformat=$(section_grep "$FILE" "推奨" 'date "+%Y-%m-%d %H:%M"')
  count_cycle1216=$(section_grep "$FILE" "出典" "20260706_1216")
  if [ "$count_jissoku" -ge 1 ] && [ "$count_dateformat" -ge 1 ] && [ "$count_cycle1216" -ge 1 ]; then
    pass 'TC-46: agent-prompts.md 推奨 has 実測値で記録 + date "+%Y-%m-%d %H:%M" + 出典 has 20260706_1216'
  elif [ "$count_jissoku" -lt 1 ]; then
    fail "TC-46: agent-prompts.md 推奨 section missing '実測値で記録' (cycle 20260706_1216 #3 未実装)"
  elif [ "$count_dateformat" -lt 1 ]; then
    fail 'TC-46: agent-prompts.md 推奨 section missing date "+%Y-%m-%d %H:%M" literal'
  else
    fail "TC-46: agent-prompts.md 出典 section missing '20260706_1216' reference"
  fi
fi

# --- codified rules batch (7 rule files + spec template) ---
# Each TC-47..64 pins its clause by FOUR region-limited section_grep checks:
#   (1) phrase1 + (2) phrase2 — a contiguous phrase pair capturing the clause's core
#       causality (prohibition句 + 対応句), each verified pre-existing count=0 in-section
#       (removal of the clause drives count to 0, so a single word cannot false-pass);
#   (3) the full-path inline source ref in the SAME target section (body-to-source binding
#       — pairs with the inline citation migration);
#   (4) the same full-path ref in ## 出典.
# The docs/cycles/<file>.md #N literal is inspection data (grep argument only), not a
# comment identifier.

# clause_check <tc> <file> <section> <phrase1> <phrase2> <full-path ref>
clause_check() {
  local tc="$1" file="$2" sec="$3" p1="$4" p2="$5" ref="$6"
  if [ ! -f "$file" ]; then
    fail "$tc: $file does not exist"
    return
  fi
  local c1 c2 cin csrc
  c1=$(section_grep "$file" "$sec" "$p1")
  c2=$(section_grep "$file" "$sec" "$p2")
  cin=$(section_grep "$file" "$sec" "$ref")
  csrc=$(section_grep "$file" "出典" "$ref")
  if [ "$c1" -ge 1 ] && [ "$c2" -ge 1 ] && [ "$cin" -ge 1 ] && [ "$csrc" -ge 1 ]; then
    pass "$tc: $sec has clause phrase pair + inline full-path ref + 出典 ref"
  elif [ "$c1" -lt 1 ]; then
    fail "$tc: $sec section missing phrase '$p1'"
  elif [ "$c2" -lt 1 ]; then
    fail "$tc: $sec section missing phrase '$p2'"
  elif [ "$cin" -lt 1 ]; then
    fail "$tc: $sec section missing inline full-path source ref '$ref'"
  else
    fail "$tc: 出典 section missing source ref '$ref'"
  fi
}

# TC-60: rules/agent-prompts.md 推奨 — フェーズ完了マーカー clause
echo ""
echo "TC-60: agent-prompts.md 推奨 委譲 worker フェーズ完了マーカー clause"
clause_check "TC-60" "$RULES_DIR/agent-prompts.md" "推奨" \
  "フェーズ完了マーカー" "SYNC-PLAN 完了マーカー欠落" \
  "docs/cycles/20260717_1126_approval-reorder.md #4"

# TC-61: rules/agent-prompts.md 推奨 — timestamp Progress Log 追記全般 clause
echo ""
echo "TC-61: agent-prompts.md 推奨 timestamp 契約 Progress Log 追記全般拡張 clause"
# 追記をシェルで行う前提（TS=$(date) の変数展開）は、Bash でのファイル書き込みを止める
# hook と矛盾するため、実測値を Edit で書く形へ改めた。
clause_check "TC-61" "$RULES_DIR/agent-prompts.md" "推奨" \
  "Progress Log 追記全般" "その値を Edit で書く" \
  "docs/cycles/20260721_1503_rules-load-trigger-reclassification.md #2"

# TC-65: skills/spec Plan File Template — override forgery-path closure (both langs).
# The fenced '- override:' field must be VALUE-LESS so a verbatim template copy does NOT
# satisfy the pre-red-gate contract `^- override: [^ ]` (a placeholder value like
# '- override: [BLOCK...]' would forge the evidence check). The evidence-requirement
# description must live in fence-EXTERNAL prose. The '厳密形式' note and the nested
# review_attempts '- {started:' form must remain intact.
echo ""
echo "TC-65: spec templates have value-less '- override:' in fence (no gate-regex match) + 実証跡 note in prose + 厳密形式 + nested '- {started:' intact (both langs)"
SPEC_EN="$BASE_DIR/skills/spec/reference.md"
SPEC_JA="$BASE_DIR/skills/spec/reference.ja.md"
# printf oracle: prove the gate regex the template must respect. A value-less override
# must NOT match; a filled override (real evidence) must match.
oracle_empty=$(printf '%s\n' '- override:' | grep -cE '^- override: [^ ]' || true)
oracle_filled=$(printf '%s\n' '- override: 2026-01-01 human approval via ExitPlanMode' | grep -cE '^- override: [^ ]' || true)
if [ ! -f "$SPEC_EN" ]; then
  fail "TC-65: skills/spec/reference.md does not exist"
elif [ ! -f "$SPEC_JA" ]; then
  fail "TC-65: skills/spec/reference.ja.md does not exist"
elif [ "$oracle_empty" -ne 0 ] || [ "$oracle_filled" -ne 1 ]; then
  fail "TC-65: gate-regex printf oracle broken (empty=$oracle_empty expect 0, filled=$oracle_filled expect 1)"
else
  en_ovr=$(plan_template_fence_override "$SPEC_EN")
  ja_ovr=$(plan_template_fence_override "$SPEC_JA")
  en_has=$(printf '%s\n' "$en_ovr" | grep -cF -- '- override:' || true)
  ja_has=$(printf '%s\n' "$ja_ovr" | grep -cF -- '- override:' || true)
  en_forge=$(printf '%s\n' "$en_ovr" | grep -cE '^- override: [^ ]' || true)
  ja_forge=$(printf '%s\n' "$ja_ovr" | grep -cE '^- override: [^ ]' || true)
  en_ev=$(plan_template_prose "$SPEC_EN" "実証跡")
  ja_ev=$(plan_template_prose "$SPEC_JA" "実証跡")
  en_strict=$(plan_template_grep "$SPEC_EN" "厳密形式")
  ja_strict=$(plan_template_grep "$SPEC_JA" "厳密形式")
  en_nested=$(plan_template_grep "$SPEC_EN" "- {started:")
  ja_nested=$(plan_template_grep "$SPEC_JA" "- {started:")
  if [ "$en_has" -ge 1 ] && [ "$ja_has" -ge 1 ] \
     && [ "$en_forge" -eq 0 ] && [ "$ja_forge" -eq 0 ] \
     && [ "$en_ev" -ge 1 ] && [ "$ja_ev" -ge 1 ] \
     && [ "$en_strict" -ge 1 ] && [ "$ja_strict" -ge 1 ] \
     && [ "$en_nested" -ge 1 ] && [ "$ja_nested" -ge 1 ]; then
    pass "TC-65: value-less override in fence (no forgery match) + 実証跡 prose note + 厳密形式 + nested review_attempts intact (both langs)"
  elif [ "$en_has" -lt 1 ] || [ "$ja_has" -lt 1 ]; then
    fail "TC-65: fenced '- override:' field line missing (en=$en_has ja=$ja_has)"
  elif [ "$en_forge" -ne 0 ] || [ "$ja_forge" -ne 0 ]; then
    fail "TC-65: fenced '- override:' carries a value → template copy forges gate regex '^- override: [^ ]' (en=$en_forge ja=$ja_forge); keep the template field value-less"
  elif [ "$en_ev" -lt 1 ] || [ "$ja_ev" -lt 1 ]; then
    fail "TC-65: fence-external prose missing '実証跡' evidence-requirement note (en=$en_ev ja=$ja_ev)"
  elif [ "$en_strict" -lt 1 ] || [ "$ja_strict" -lt 1 ]; then
    fail "TC-65: Plan File Template missing '厳密形式' note (en=$en_strict ja=$ja_strict)"
  else
    fail "TC-65: Plan File Template nested review_attempts '- {started:' not intact (en=$en_nested ja=$ja_nested)"
  fi
fi

# Summary
echo ""
echo "=== Summary ==="
echo "PASS: $PASS / FAIL: $FAIL / TOTAL: $((PASS + FAIL))"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
