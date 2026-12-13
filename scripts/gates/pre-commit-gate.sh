#!/bin/bash
# pre-commit-gate.sh - Deterministic gate before COMMIT phase
#
# Purpose:
#   LLMはレビューなしでCOMMITに直行することがある。
#   このスクリプトはCycle docの状態を機械的に検証し、
#   REVIEW（敵対的レビュー 1 回 + 指摘の振り分け。skills/orchestrate/adversarial-review.md）が
#   完了していなければ COMMITフェーズへの遷移をBLOCKする。
#   CONSTITUTION.md 原則6「決定論的プロセス保証」の実装。
#
# Usage: pre-commit-gate.sh [project_root]
# Exit 0 = PASS, Exit 1 = BLOCK
#
# Checks:
#   1・2 は「最後の `### ... - REVIEW` 見出しから次の `### ` 見出しの手前まで」の節だけを見る
#   1. REVIEW Phase completed in Progress Log
#   2. Codex review count line recorded (only when `which codex` succeeds).
#      `- Codex review: 直す N / 人間に戻す M / 記録のみ K`、または代行の形
#      `- Codex review: 失敗（<理由>）。adversarial-reviewer で代行: ...`。Codex が無い環境は
#      `- Adversarial review: ...` で足りる（この検査自体が走らない）
#   3. Retrospective status (retro_status: captured/resolved required;
#      none/empty/invalid/absent all BLOCK — absent is a bypass risk since
#      cycle-retrospective idempotency also treats absent as skip)
#   4. pre-red-gate record: the last `### ... - PRE-RED GATE` entry in the Progress Log
#      has `- pre-red-gate: PASS` (or OVERRIDE with a non-blank reason)
#   5. fail-before-fix (only when .claude/dev-crew.json has a top-level `"fail_before_fix": true`):
#      runs fail-before-fix.sh next to this gate. PASS only for rc 0 with `RESULT: PASS`.
#      NO_TESTS / PASSES_BEFORE pass only with `- fail-before-fix: 対象外（<reason>）` in the last
#      `### ... - FAIL-BEFORE-FIX` entry. FAILS_NOW / UNKNOWN / anything else always BLOCK

set -euo pipefail

GATE_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

# Progress Log の最後の `### ... - <name>` entry の本文を出す。検査 4 と 5 が共有する。
# fence の中は見出しにも本文にも数えない。fence は 3 文字までの字下げを許し、開いた記号の文字と
# 長さを覚えて、同じ文字で同じ長さ以上の、記号だけの行で閉じる（4 つの backtick の中の 3 つの
# backtick の行で閉じない）。見出しは行末まで一致させる（`- PRE-RED GATEKEEPER` に当たらない）
last_entry_body() { # name
  NAME="$1" awk '
    BEGIN { name = ENVIRON["NAME"]; suf = " - " name; fc = ""; fl = 0 }
    {
      line = $0; ind = 0
      while (ind < 3 && substr(line, 1, 1) == " ") { line = substr(line, 2); ind++ }
      c = substr(line, 1, 1); n = 0
      if (c == "`" || c == "~") { while (substr(line, n + 1, 1) == c) n++ }
      if (n < 3) c = ""
      if (fc != "") {
        if (c == fc && n >= fl && substr(line, n + 1) ~ /^[[:space:]]*$/) { fc = ""; fl = 0 }
        next
      }
      if (c != "") { fc = c; fl = n; next }
    }
    # 見出しの字下げは 3 文字まで許される。h1 と h2 のどちらでも節が閉じる（付録の記録を数えない）
    line ~ /^##?([ \t]|$)/ { inlog = ($0 ~ /^## Progress Log[[:space:]]*$/); on = 0; next }
    !inlog { next }
    /^### / {
      s = $0; sub(/[[:space:]]+$/, "", s)
      p = length(s) - length(suf) + 1
      on = (p >= 5 && substr(s, p) == suf)
      if (on) buf = ""
      next
    }
    on { buf = buf $0 "\n" }
    END { printf "%s", buf }
  ' "$ACTIVE_CYCLE"
}

# 全角括弧の中身（最初の `）` まで）が空白だけでないか。全角空白と U+00A0 はバイト列で先に除く
# （C ロケールでは [[:space:]] がどちらにも一致しない）。括弧式に全角括弧を入れると C ロケールで
# バイト単位になるので、取り出しは前方・後方除去で行う
reason_nonblank() { # text after the opening （
  local r="${1%%）*}"
  r="${r//　/}"
  r="${r//$'\xc2\xa0'/}"
  r="${r//[[:space:]]/}"
  [ -n "$r" ]
}

ARG="${1:-.}"
PROJECT_ROOT="."
ACTIVE_CYCLE=""

# $1 is polymorphic: a `.md` file path selects that doc explicitly; a directory
# falls back to picking the updated-latest non-DONE doc; anything else is rejected.
if [ -f "$ARG" ] && case "$ARG" in *.md) true;; *) false;; esac; then
  # Explicit mode: inspect only the given doc (enumerate-and-reject on bad state)
  ACTIVE_CYCLE="$ARG"
  # Normalize to absolute path (no realpath dependency) so the docs/cycles/
  # containment check can't be bypassed via relative-path tricks.
  ARG_ABS="$(cd "$(dirname "$ACTIVE_CYCLE")" && pwd)/$(basename "$ACTIVE_CYCLE")"
  case "$ARG_ABS" in
    */docs/cycles/*.md) : ;;
    *) echo "BLOCK: cycle doc must reside under docs/cycles/ (got: $ARG)"; exit 1 ;;
  esac
  phase=$(awk '/^---$/{c++;next} c==1{print}' "$ACTIVE_CYCLE" | grep '^phase:' | head -1 | sed 's/^phase: *//' || true)
  if [ -z "$phase" ]; then
    echo "BLOCK: invalid cycle doc '$ACTIVE_CYCLE' (no phase field)"
    exit 1
  fi
  if [ "$phase" = "DONE" ]; then
    echo "BLOCK: cycle doc '$ACTIVE_CYCLE' is already DONE"
    exit 1
  fi
  PROJECT_ROOT=$(dirname "$(dirname "$(dirname "$ARG_ABS")")")
  echo "Active Cycle: $ACTIVE_CYCLE"
elif [ -d "$ARG" ]; then
  # Directory mode: fall back to updated-latest non-DONE doc (manual / legacy use)
  PROJECT_ROOT="$ARG"
  candidates=""
  for f in "$PROJECT_ROOT"/docs/cycles/*.md; do
    [ -f "$f" ] || continue
    phase=$(awk '/^---$/{c++;next} c==1{print}' "$f" | grep '^phase:' | head -1 | sed 's/^phase: *//' || true)
    [ -z "$phase" ] && continue  # Skip docs without phase field (old format / no frontmatter)
    [ "$phase" = "DONE" ] && continue
    updated=$(awk '/^---$/{c++;next} c==1{print}' "$f" | grep '^updated:' | head -1 | sed 's/^updated: *//' | tr 'T' ' ' || true)
    [ -z "$updated" ] && updated="0000-00-00"
    # ISO-T normalized to space so ISO-T and space-separated updated values
    # compare consistently. Full-line lexicographic compare (no field-splitting
    # sort -k) keeps the tie-break deterministic.
    candidates="${candidates}${updated}"$'\t'"${f}"$'\n'
  done
  ACTIVE_CYCLE=$(printf '%s' "$candidates" | sort | tail -1 | cut -f2)
  if [ -z "$ACTIVE_CYCLE" ]; then
    echo "BLOCK: No active Cycle doc found."
    exit 1
  fi
  echo "Active Cycle: $ACTIVE_CYCLE"
else
  echo "BLOCK: invalid argument '$ARG' (expected project root dir or cycle doc .md path)"
  exit 1
fi

# REVIEW が複数回走った cycle では最後の REVIEW 節だけが現在の判定対象。
# 節の範囲は「最後の `### ... - REVIEW` 見出しから次の `### ` 見出しの手前まで」。
# Plan Review Record や後続の COMMIT 節にある似た行で検査が通らないようにする。
# コードブロック内の `### ` 行は見出しではないので、節の開始にも終端にも使わない。
REVIEW_SECTION=$(awk '
  /^```/ { fence = !fence }
  !fence && /^### / { on = ($0 ~ /^### .* - REVIEW/); if (on) buf = "" }
  on { buf = buf $0 "\n" }
  END { printf "%s", buf }
' "$ACTIVE_CYCLE")

# 1. Check REVIEW record in Progress Log (anchored to phase header)
if ! grep -qi 'Phase completed' <<<"$REVIEW_SECTION"; then
  echo "BLOCK: REVIEW not completed in Progress Log. Run the REVIEW phase (adversarial review, see skills/orchestrate/adversarial-review.md) before commit."
  exit 1
fi

# 2. Codex code review check (only when codex is available)
COUNT_RE='^- Codex review: (失敗（[^）]*）。adversarial-reviewer で代行: )?直す [0-9]+ / 人間に戻す [0-9]+ / 記録のみ [0-9]+'
if which codex > /dev/null 2>&1; then
  if ! grep -qE "$COUNT_RE" <<<"$REVIEW_SECTION"; then
    echo "BLOCK: Codex review result not recorded. Record the REVIEW count line ('- Codex review: 直す N / 人間に戻す M / 記録のみ K', or the adversarial-reviewer substitute form) in the REVIEW entry before commit."
    exit 1
  fi
fi

# 3. Retrospective check (defense in depth with validate-cycle-frontmatter.sh).
#    Since A1, retro_status is mandatory for new Cycle docs (sync-plan initializes it).
#    Field absence would allow bypass (merge conflict, manual removal) because
#    cycle-retrospective's idempotency also treats absent as skip — gate must BLOCK.
retro_status_line=$(awk '/^---$/{c++;next} c==1{print}' "$ACTIVE_CYCLE" | grep '^retro_status:' | head -1 || true)
if [ -z "$retro_status_line" ]; then
  echo "BLOCK: retro_status field missing from frontmatter. Add 'retro_status: none' and run cycle-retrospective."
  exit 1
fi
retro_status=$(echo "$retro_status_line" | sed 's/^retro_status: *//')
case "$retro_status" in
  captured|resolved) ;;  # PASS
  none)
    echo "BLOCK: retro_status=none. Run cycle-retrospective before commit."
    exit 1 ;;
  "")
    echo "BLOCK: retro_status is present but empty. Set to one of: none | captured | resolved."
    exit 1 ;;
  *)
    echo "BLOCK: invalid retro_status value: '$retro_status' (expected: none | captured | resolved)."
    exit 1 ;;
esac

# 4. pre-red-gate の実行記録。Progress Log の最後の `### ... - PRE-RED GATE` entry だけを見る。
#    REVIEW_SECTION の awk と違い、本文の収集でも fence の中を飛ばす（コード例の PASS で通さない）。
#    OVERRIDE は全角括弧の中が空白だけなら認めない。
PRG_REC=$(last_entry_body "PRE-RED GATE")
PRG_LINES=$(grep -E '^- pre-red-gate: (PASS([[:space:]].*|（.*|\(.*)?|OVERRIDE（.+）.*)$' <<<"$PRG_REC" || true)
prg_ok=0
while IFS= read -r prg_line; do
  case "$prg_line" in
    "- pre-red-gate: OVERRIDE（"*)
      reason_nonblank "${prg_line#- pre-red-gate: OVERRIDE（}" && prg_ok=1 ;;
    ?*) prg_ok=1 ;;
  esac
done <<<"$PRG_LINES"
if [ "$prg_ok" -ne 1 ]; then
  # 実行コマンドを BLOCK の出力からそのまま流せるよう、gate 自身の絶対パスから組み立てる
  echo "BLOCK: pre-red-gate result not recorded."
  # %q で出すので、パスに $() や引用符があっても bash -c で再評価されない
  printf 'Run: bash %q %q\n' "$GATE_DIR/pre-red-gate.sh" "$ACTIVE_CYCLE"
  echo "Then append to the Progress Log:"
  echo "### YYYY-MM-DD HH:MM - PRE-RED GATE"
  echo "- pre-red-gate: PASS"
  echo "If pre-red-gate keeps BLOCKing and cannot be fixed, ask the human. Only after approval write: - pre-red-gate: OVERRIDE（<approval>）"
  exit 1
fi

# 5. 直す前に落ちるテスト。dev-crew.json のトップレベルの真偽値で有効にした repo だけで流す。
#    key の文字列が無ければ python を呼ばない（導入先は今と同じ動き）。key があるのに読めないときは、
#    有効にしたつもりの設定を黙って外さないよう BLOCK する
FBF_CFG="$PROJECT_ROOT/.claude/dev-crew.json"
fbf_on="no"
if [ -f "$FBF_CFG" ] && grep -F -e 'fail_before_fix' -e '\' "$FBF_CFG" >/dev/null 2>&1; then
  # バックスラッシュがあれば key の綴りを escape で隠せるので、python に読ませる
  fbf_on=$(python3 -I -c '
import json, sys
def bad(c):
    raise ValueError(c)
try:
    with open(sys.argv[1], encoding="utf-8") as f:
        d = json.load(f, parse_constant=bad)
except Exception:
    print("error")
    sys.exit(0)
print("yes" if isinstance(d, dict) and d.get("fail_before_fix") is True else "no")
' "$FBF_CFG" 2>/dev/null) || fbf_on="error"
fi
case "$fbf_on" in
  no)
    echo "SKIP: fail-before-fix not enabled" ;;
  yes)
    FBF_OUT=$(bash "$GATE_DIR/fail-before-fix.sh" "$PROJECT_ROOT" 2>&1) && FBF_RC=0 || FBF_RC=$?
    FBF_RES="${FBF_OUT%%$'\n'*}"
    printf '%s\n' "$FBF_OUT"
    case "$FBF_RC|$FBF_RES" in
      "0|RESULT: PASS")
        echo "PASS: fail-before-fix" ;;
      "1|RESULT: NO_TESTS" | "1|RESULT: PASSES_BEFORE")
        FBF_REC=$(last_entry_body "FAIL-BEFORE-FIX")
        FBF_LINES=$(grep -E '^- fail-before-fix: 対象外（.+）.*$' <<<"$FBF_REC" || true)
        fbf_reason=""
        while IFS= read -r fbf_line; do
          [ -n "$fbf_line" ] || continue
          fbf_r="${fbf_line#- fail-before-fix: 対象外（}"
          if reason_nonblank "$fbf_r"; then
            fbf_reason="${fbf_r%%）*}"
          fi
        done <<<"$FBF_LINES"
        if [ -z "$fbf_reason" ]; then
          echo "BLOCK: fail-before-fix: ${FBF_RES#RESULT: } (no changed test fails before the fix)."
          echo "If this cycle has no test that should fail before the fix (docs only, refactor), append to the Progress Log:"
          echo "### YYYY-MM-DD HH:MM - FAIL-BEFORE-FIX"
          echo "- fail-before-fix: 対象外（<理由>）"
          exit 1
        fi
        echo "PASS: fail-before-fix: 対象外（${fbf_reason}） (${FBF_RES#RESULT: })" ;;
      "1|RESULT: FAILS_NOW" | "1|RESULT: UNKNOWN")
        echo "BLOCK: fail-before-fix: ${FBF_RES#RESULT: } (not exemptable; fix the cause shown above)."
        exit 1 ;;
      *)
        echo "BLOCK: fail-before-fix returned an unexpected result (rc=$FBF_RC, first line: '$FBF_RES')."
        exit 1 ;;
    esac ;;
  *)
    echo "BLOCK: cannot read fail_before_fix in $FBF_CFG (python3 missing or invalid JSON)."
    exit 1 ;;
esac

echo "PASS: All pre-COMMIT gate checks passed."
exit 0
