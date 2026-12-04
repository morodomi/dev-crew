#!/bin/bash
# test-decision-ledger.sh - scripts/decision-ledger.sh (AskUserQuestion の件数を台帳に残す) tests
#
# 契約（GREEN はこれに合わせる）:
#   呼び方   bash scripts/decision-ledger.sh record [--projects-dir DIR] [--ledger FILE]
#            bash scripts/decision-ledger.sh summary [--ledger FILE]
#            既定の projects_dir は $HOME/.claude/projects
#            既定の台帳は ${XDG_DATA_HOME:-$HOME/.local/share}/dev-crew/decision-ledger.tsv
#   台帳     1 行目（タブ区切り）:
#              session_id<TAB>month<TAB>project<TAB>asks<TAB>questions<TAB>multi_select<TAB>unparsed<TAB>with_rec<TAB>took_rec<TAB>other_option<TAB>free_text
#            行は (session_id, month) の昇順。project は projects_dir 直下のディレクトリ名。権限 600
#   record   stdout: recorded: new N / updated M / kept K; ledger rows T
#            stderr の警告は 'WARN: ' で始まる:
#              WARN: <session_id>: skipped N malformed line(s)
#              WARN: <session_id>: kept existing rows (...)
#              WARN: <session_id>: tool_use id <id> repeated with different input
#            session_id はファイル名から .jsonl を除いたもの
#   誤り     使い方の誤り（不明なサブコマンド、存在しない projects_dir、引数の不足）:
#              stderr に 'ERROR: ' で始まる行、exit 2
#            壊れた台帳（ヘッダが違う、列の数が違う行）: 'ERROR: ' で exit 1、台帳は書き換えない
#   summary  stdout 1 行目: # dev-crew を使った session 全体の質問（skill の実行中に限らない）
#            2 行目: month<TAB>sessions<TAB>questions<TAB>multi_select<TAB>unparsed<TAB>with_rec<TAB>took_rec<TAB>took_rec_pct<TAB>free_text
#            以降 month 昇順。took_rec_pct は 100*took_rec/with_rec の整数（切り捨て）、with_rec が 0 なら '-'
#
# 期待値は fixture から手で決めた literal。スクリプトの出力から作らない。
# HOME の実データ（~/.claude/projects、~/.local/share）には触れない（台帳は --ledger か mktemp の XDG/HOME）。
#
# TC-01: 2 問の ask（推奨どおり + 自由記述）が 1 行になる
# TC-02: dev-crew を使っていない session は行が無い。<command-name> だけの session は記録される
# TC-03: isSidechain の行と 2 階層下の jsonl は数えない
# TC-04: (推奨) の label・推奨なし・推奨付きで別の選択肢
# TC-05: tool_result が無い・拒否された質問は unparsed
# TC-06: 壊れた JSON の行は飛ばし、飛ばした行数を stderr に出す
# TC-07: record を 2 回流しても台帳がバイト単位で同じ
# TC-08: ask を足すと行が更新され、重複しない
# TC-09: ファイルを消しても行が残る
# TC-10: 質問文・label・答えの中身が台帳に入らない
# TC-11: summary の月ごとの集計（分母に unparsed を入れない、with_rec 0 は '-'）
# TC-12: 同じ tool_use id は最初の 1 回だけ数え、入力が違う組は警告
# TC-13: 使い方の誤りは exit 2 で台帳を作らない
# TC-14: --ledger 無しで XDG_DATA_HOME / HOME の既定パスに権限 600 で作る
# TC-15: 複数選択は multi_select、答えの無い複数選択は unparsed
# TC-16: 壊れた行・件数減の session は既存の行を残す。台帳に無い session は記録される
# TC-17: 質問した月ごとに行が分かれる（timestamp 無しは unknown）
# TC-18: 壊れた台帳は exit 1 で、台帳がバイト単位で変わらない

set -uo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$BASE_DIR/scripts/decision-ledger.sh"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

echo "=== Decision Ledger Tests ==="

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

# ---- per-TC assertion bookkeeping -------------------------------------------
TC_NAME=""
TC_BAD=0
TC_MSGS=""

tc() { TC_NAME="$1"; TC_BAD=0; TC_MSGS=""; }

# chk <label> <expected> <actual>
chk() {
  if [ "$2" != "$3" ]; then
    TC_BAD=1
    TC_MSGS="${TC_MSGS}"$'\n'"      - $1: expected [$2] got [$3]"
  fi
}

# chk_has <label> <haystack> <needle>
chk_has() {
  case "$2" in
    *"$3"*) : ;;
    *) TC_BAD=1; TC_MSGS="${TC_MSGS}"$'\n'"      - $1: [$3] not found in [$2]" ;;
  esac
}

# chk_lacks <label> <haystack> <needle>
chk_lacks() {
  case "$2" in
    *"$3"*) TC_BAD=1; TC_MSGS="${TC_MSGS}"$'\n'"      - $1: [$3] must not appear in [$2]" ;;
    *) : ;;
  esac
}

tc_end() {
  if [ "$TC_BAD" -eq 0 ]; then
    pass "$TC_NAME"
  else
    fail "$TC_NAME$TC_MSGS"
  fi
}

# ---- fixture builders --------------------------------------------------------
TS="2026-12-01T00:01:00.000Z"

# tabline a b c -> a<TAB>b<TAB>c
tabline() { local IFS=$'\t'; printf '%s\n' "$*"; }

HEADER=$(tabline session_id month project asks questions multi_select unparsed with_rec took_rec other_option free_text)
SUMMARY_TITLE='# dev-crew を使った session 全体の質問（skill の実行中に限らない）'
SUMMARY_HEADER=$(tabline month sessions questions multi_select unparsed with_rec took_rec took_rec_pct free_text)

# q <text> <multiSelect true|false> <label>...
q() {
  local text="$1" multi="$2" o="" l
  shift 2
  for l in "$@"; do
    o="${o:+$o,}{\"label\":\"$l\",\"description\":\"d\"}"
  done
  printf '{"question":"%s","header":"h","multiSelect":%s,"options":[%s]}' "$text" "$multi" "$o"
}

# qrec <text>: single-select with a recommended option A and a plain option B
qrec() { q "$1" false "A (Recommended)" "B"; }

# ask_line <timestamp or empty> <tool_use id> <question json>...   (SIDE=true makes it a sidechain line)
ask_line() {
  local ts="$1" id="$2" qs="" x tsf=""
  shift 2
  for x in "$@"; do qs="${qs:+$qs,}$x"; done
  [ -n "$ts" ] && tsf="\"timestamp\":\"$ts\","
  printf '{"type":"assistant","isSidechain":%s,%s"sessionId":"x","message":{"role":"assistant","content":[{"type":"tool_use","id":"%s","name":"AskUserQuestion","input":{"questions":[%s]}}]}}\n' \
    "${SIDE:-false}" "$tsf" "$id" "$qs"
}

# pair <question> <answer> -> \"question\"=\"answer\" (escaped for embedding in a JSON string)
pair() { printf '\\"%s\\"=\\"%s\\"' "$1" "$2"; }

# ans_line <timestamp> <tool_use id> <pair>...
ans_line() {
  local ts="$1" id="$2" ps="" x
  shift 2
  for x in "$@"; do ps="${ps:+$ps, }$x"; done
  printf '{"type":"user","isSidechain":false,"timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":"Your questions have been answered: %s. You can now continue with these answers in mind."}]}}\n' \
    "$ts" "$id" "$ps"
}

# declined_line <timestamp> <tool_use id>: a tool_result with no '"<question>"="' in it
declined_line() {
  printf '{"type":"user","isSidechain":false,"timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"%s","content":"The user doesn'"'"'t want to proceed with this tool use. The tool use was rejected."}]}}\n' "$1" "$2"
}

skill_line() {
  printf '{"type":"assistant","isSidechain":false,"timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"toolu_S","name":"Skill","input":{"skill":"dev-crew:spec"}}]}}\n' "${1:-$TS}"
}

other_skill_line() {
  printf '{"type":"assistant","isSidechain":false,"timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":"toolu_O","name":"Skill","input":{"skill":"other-plugin:spec"}}]}}\n' "${1:-$TS}"
}

cmd_line() {
  printf '{"type":"user","isSidechain":false,"timestamp":"%s","message":{"role":"user","content":"<command-name>/dev-crew:orchestrate</command-name>"}}\n' "${1:-$TS}"
}

# fresh: new projects_dir P (with project dir p1) and ledger path L for this TC
N=0
fresh() {
  N=$((N + 1))
  P="$T/proj$N"
  L="$T/led$N.tsv"
  mkdir -p "$P/p1"
}

# run <args...> -> sets out, err, rc
run() {
  out=$(bash "$SCRIPT" "$@" 2>"$T/err.txt")
  rc=$?
  err=$(cat "$T/err.txt")
}

# ledger readers (empty output when the ledger is missing)
row() { awk -F'\t' -v s="$2" -v m="$3" 'NR>1 && $1==s && $2==m' "$1" 2>/dev/null; }
data_count() { awk 'NR>1' "$1" 2>/dev/null | wc -l | tr -d ' '; }
header_of() { head -n 1 "$1" 2>/dev/null; }
col() {
  awk -F'\t' -v s="$2" -v m="$3" -v c="$4" \
    'NR==1{for(i=1;i<=NF;i++)h[$i]=i;next} $1==s&&$2==m{print $(h[c])}' "$1" 2>/dev/null
}
perm() { stat -c '%a' "$1" 2>/dev/null || stat -f '%Lp' "$1" 2>/dev/null; }

# ============================================================================
# TC-01
# Given dev-crew:spec を使った session に 2 問の ask が 1 回（推奨どおり + 自由記述、2 問とも推奨付き）
# When  record
# Then  行が 1 つ: asks=1 questions=2 with_rec=2 took_rec=1 free_text=1
# ============================================================================
tc "TC-01: one ask with two questions (took recommendation + free text) becomes one row"
fresh
{
  skill_line "2026-12-01T00:00:00.000Z"
  ask_line "$TS" toolu_A "$(qrec Q1)" "$(qrec Q2)"
  ans_line "2026-12-01T00:02:00.000Z" toolu_A "$(pair Q1 'A (Recommended)')" "$(pair Q2 'my own idea')"
} > "$P/p1/s01.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "stdout" "recorded: new 1 / updated 0 / kept 0; ledger rows 1" "$out"
chk "header" "$HEADER" "$(header_of "$L")"
chk "data rows" "1" "$(data_count "$L")"
chk "row" "$(tabline s01 2026-12 p1 1 2 0 0 2 1 0 1)" "$(row "$L" s01 2026-12)"
tc_end

# ============================================================================
# TC-02
# Given dev-crew を使っていない session（他 plugin の Skill + ask）と、<command-name> だけで使った session
# When  record
# Then  前者は行が無く、後者は記録される
# ============================================================================
tc "TC-02: sessions without dev-crew are skipped; <command-name>/dev-crew: alone counts"
fresh
{
  other_skill_line
  ask_line "$TS" toolu_P "$(qrec QP)"
  ans_line "$TS" toolu_P "$(pair QP 'A (Recommended)')"
} > "$P/p1/s02-plain.jsonl"
{
  cmd_line
  ask_line "$TS" toolu_C "$(qrec QC)"
  ans_line "$TS" toolu_C "$(pair QC 'A (Recommended)')"
} > "$P/p1/s02-cmd.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "data rows" "1" "$(data_count "$L")"
chk "cmd session row" "$(tabline s02-cmd 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s02-cmd 2026-12)"
chk "plain session has no row" "" "$(row "$L" s02-plain 2026-12)"
tc_end

# ============================================================================
# TC-03
# Given isSidechain:true の行の ask と、projects_dir の 2 階層下の jsonl
# When  record
# Then  どちらも数えない
# ============================================================================
tc "TC-03: sidechain asks and jsonl files two levels down are not counted"
fresh
{
  skill_line
  ask_line "$TS" toolu_M "$(qrec QM)"
  ans_line "$TS" toolu_M "$(pair QM 'A (Recommended)')"
  SIDE=true ask_line "$TS" toolu_X "$(qrec QX1)" "$(qrec QX2)"
  ans_line "$TS" toolu_X "$(pair QX1 'A (Recommended)')" "$(pair QX2 'A (Recommended)')"
} > "$P/p1/s03.jsonl"
mkdir -p "$P/p1/s03/subagents"
{
  skill_line
  ask_line "$TS" toolu_N "$(qrec QN)"
  ans_line "$TS" toolu_N "$(pair QN 'A (Recommended)')"
} > "$P/p1/s03/subagents/agent-x.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "data rows" "1" "$(data_count "$L")"
chk "main session counts only the non-sidechain ask" "$(tabline s03 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s03 2026-12)"
chk "nested file has no row" "" "$(row "$L" agent-x 2026-12)"
tc_end

# ============================================================================
# TC-04
# Given 推奨の label が (推奨) の質問、推奨の無い質問、推奨でない選択肢を選んだ推奨付きの質問
# When  record
# Then  with_rec・took_rec・other_option が手で決めた値（推奨の無い質問は with_rec に入らない）
# ============================================================================
tc "TC-04: (推奨) label counts as recommended; questions without a recommendation stay out of with_rec"
fresh
{
  skill_line
  ask_line "$TS" toolu_1 "$(q Q1 false 'X (推奨)' 'Y')"
  ans_line "$TS" toolu_1 "$(pair Q1 'X (推奨)')"
  ask_line "$TS" toolu_2 "$(q Q2 false 'X (推奨)' 'Y')"
  ans_line "$TS" toolu_2 "$(pair Q2 'Y')"
} > "$P/p1/s04a.jsonl"
{
  skill_line
  ask_line "$TS" toolu_3 "$(q Q3 false 'P' 'Q')"
  ans_line "$TS" toolu_3 "$(pair Q3 'P')"
} > "$P/p1/s04b.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "s04a (推奨 took, 推奨付きで別の選択肢)" "$(tabline s04a 2026-12 p1 2 2 0 0 2 1 1 0)" "$(row "$L" s04a 2026-12)"
chk "s04b with_rec (no recommendation)" "0" "$(col "$L" s04b 2026-12 with_rec)"
chk "s04b took_rec (no recommendation)" "0" "$(col "$L" s04b 2026-12 took_rec)"
chk "s04b questions" "1" "$(col "$L" s04b 2026-12 questions)"
chk "s04b unparsed" "0" "$(col "$L" s04b 2026-12 unparsed)"
tc_end

# ============================================================================
# TC-05
# Given tool_result が無い ask と、拒否された ask（本文に "<質問>"=" が無い）
# When  record
# Then  unparsed に数え、with_rec に入れない
# ============================================================================
tc "TC-05: missing and declined answers are unparsed and stay out of with_rec"
fresh
{
  skill_line
  ask_line "$TS" toolu_N1 "$(qrec QN1)"
  ask_line "$TS" toolu_N2 "$(qrec QN2)"
  declined_line "$TS" toolu_N2
} > "$P/p1/s05.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "row" "$(tabline s05 2026-12 p1 2 2 0 2 0 0 0 0)" "$(row "$L" s05 2026-12)"
tc_end

# ============================================================================
# TC-06
# Given 壊れた JSON の行を含む session
# When  record
# Then  exit 0 で残りの行を数え、stderr に飛ばした行数を出す
# ============================================================================
tc "TC-06: malformed JSON lines are skipped and reported on stderr"
fresh
{
  skill_line
  printf '%s\n' '{not json'
  ask_line "$TS" toolu_K "$(qrec QK)"
  printf '%s\n' '}}}'
  ans_line "$TS" toolu_K "$(pair QK 'A (Recommended)')"
} > "$P/p1/s06.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk_has "stderr" "$err" "WARN: s06: skipped 2 malformed line(s)"
chk "row (rest of the lines are counted)" "$(tabline s06 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s06 2026-12)"
tc_end

# ============================================================================
# TC-07
# Given 同じ projects_dir
# When  record を 2 回流す
# Then  台帳が 1 回目とバイト単位で同じ
# ============================================================================
tc "TC-07: running record twice leaves the ledger byte-identical"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec Q1)"
  ans_line "$TS" toolu_A "$(pair Q1 'A (Recommended)')"
} > "$P/p1/s07a.jsonl"
{
  skill_line
  ask_line "2026-11-15T10:00:00.000Z" toolu_B "$(qrec Q2)"
  ans_line "2026-11-15T10:01:00.000Z" toolu_B "$(pair Q2 'B')"
} > "$P/p1/s07b.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "first rc" "0" "$rc"
chk "first data rows" "2" "$(data_count "$L")"
cp "$L" "$T/tc07.first" 2>/dev/null
run record --projects-dir "$P" --ledger "$L"
chk "second rc" "0" "$rc"
if [ -f "$L" ] && [ -f "$T/tc07.first" ] && cmp -s "$T/tc07.first" "$L"; then
  chk "bytes" "same" "same"
else
  chk "bytes" "same" "different or missing"
fi
tc_end

# ============================================================================
# TC-08
# Given 記録済みの session に AskUserQuestion を 1 回足す
# When  record
# Then  その行の asks が増え、行は重複しない
# ============================================================================
tc "TC-08: an added ask updates the row in place"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec Q1)"
  ans_line "$TS" toolu_A "$(pair Q1 'A (Recommended)')"
} > "$P/p1/s08.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "first rc" "0" "$rc"
chk "first stdout" "recorded: new 1 / updated 0 / kept 0; ledger rows 1" "$out"
chk "first row" "$(tabline s08 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s08 2026-12)"
{
  ask_line "$TS" toolu_B "$(qrec Q2)"
  ans_line "$TS" toolu_B "$(pair Q2 'A (Recommended)')"
} >> "$P/p1/s08.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "second rc" "0" "$rc"
chk "second stdout" "recorded: new 0 / updated 1 / kept 0; ledger rows 1" "$out"
chk "data rows" "1" "$(data_count "$L")"
chk "updated row" "$(tabline s08 2026-12 p1 2 2 0 0 2 2 0 0)" "$(row "$L" s08 2026-12)"
tc_end

# ============================================================================
# TC-09
# Given 記録済みの session のファイルを消す
# When  record
# Then  その行が台帳に残る
# ============================================================================
tc "TC-09: a row survives when the session file disappears"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec Q1)"
  ans_line "$TS" toolu_A "$(pair Q1 'A (Recommended)')"
} > "$P/p1/s09.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "first rc" "0" "$rc"
chk "first row" "$(tabline s09 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s09 2026-12)"
rm -f "$P/p1/s09.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "second rc" "0" "$rc"
chk "data rows" "1" "$(data_count "$L")"
chk "row kept" "$(tabline s09 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s09 2026-12)"
tc_end

# ============================================================================
# TC-10
# Given 質問文・label・自由記述の答えに目印の文字列を入れた session
# When  record
# Then  台帳にどの目印も無い（行は記録されている）、権限は 600
# ============================================================================
tc "TC-10: question text, labels and free-text answers never reach the ledger"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(q SECRETQ_MARK false 'SECRETLABEL_MARK (Recommended)' 'SECRETOTHER_MARK')"
  ans_line "$TS" toolu_A "$(pair SECRETQ_MARK SECRETFREE_MARK)"
} > "$P/p1/s10.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "row exists" "1" "$(data_count "$L")"
content=$(cat "$L" 2>/dev/null)
chk_lacks "ledger" "$content" "SECRETQ_MARK"
chk_lacks "ledger" "$content" "SECRETLABEL_MARK"
chk_lacks "ledger" "$content" "SECRETOTHER_MARK"
chk_lacks "ledger" "$content" "SECRETFREE_MARK"
chk "ledger permission" "600" "$(perm "$L")"
tc_end

# ============================================================================
# TC-11
# Given 10-12 月の行がある台帳（12 月は unparsed を含み、10 月は with_rec が 0）
# When  summary
# Then  月ごとの session 数・質問数・推奨どおりの割合が手で決めた値。分母に unparsed が入らず、with_rec 0 は '-'
# ============================================================================
tc "TC-11: summary aggregates per month; unparsed is not in the denominator; with_rec 0 gives '-'"
fresh
{
  printf '%s\n' "$HEADER"
  tabline a1 2026-11 p 1 3 0 0 3 2 0 1
  tabline a1 2026-12 p 1 2 0 1 1 1 0 0
  tabline a2 2026-11 p 1 2 0 0 2 2 0 0
  tabline b1 2026-12 p 2 4 1 1 2 1 1 0
  tabline c1 2026-10 p 1 1 0 0 0 0 0 0
} > "$L"
run summary --ledger "$L"
expected=$(
  printf '%s\n' "$SUMMARY_TITLE"
  printf '%s\n' "$SUMMARY_HEADER"
  tabline 2026-10 1 1 0 0 0 0 - 0
  tabline 2026-11 2 5 0 0 5 4 80 1
  tabline 2026-12 2 6 1 2 3 2 66 0
)
chk "rc" "0" "$rc"
chk "stdout" "$expected" "$out"
tc_end

# ============================================================================
# TC-12
# Given 同じ tool_use id の ask が 2 回記録されている（同じ入力の組と、入力が違う組）
# When  record
# Then  どちらも最初の 1 回だけ数え、入力が違う組だけ stderr に警告
# ============================================================================
tc "TC-12: repeated tool_use ids are counted once; differing input warns"
fresh
{
  skill_line
  ask_line "$TS" toolu_D1 "$(qrec QD1)"
  ask_line "$TS" toolu_D1 "$(qrec QD1)"
  ans_line "$TS" toolu_D1 "$(pair QD1 'A (Recommended)')"
  ask_line "$TS" toolu_D2 "$(qrec QD2)"
  ask_line "$TS" toolu_D2 "$(qrec QD2other)" "$(qrec QD2more)"
  ans_line "$TS" toolu_D2 "$(pair QD2 'A (Recommended)')"
} > "$P/p1/s12.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "row" "$(tabline s12 2026-12 p1 2 2 0 0 2 2 0 0)" "$(row "$L" s12 2026-12)"
chk_has "warning for the differing pair" "$err" "WARN: s12: tool_use id toolu_D2 repeated with different input"
chk_lacks "no warning for the identical pair" "$err" "toolu_D1"
tc_end

# ============================================================================
# TC-13
# Given 不明なサブコマンド、存在しない projects_dir、引数の不足
# When  流す
# Then  それぞれ exit 2 で 'ERROR: ' を stderr に出し、台帳は作られない
# ============================================================================
tc "TC-13: usage errors exit 2 with ERROR: and create no ledger"
fresh
run frobnicate --ledger "$L"
chk "unknown subcommand rc" "2" "$rc"
chk_has "unknown subcommand stderr" "$err" "ERROR: "
chk "unknown subcommand ledger" "absent" "$([ -e "$L" ] && echo present || echo absent)"
run record --projects-dir "$T/does-not-exist" --ledger "$L"
chk "missing projects_dir rc" "2" "$rc"
chk_has "missing projects_dir stderr" "$err" "ERROR: "
chk "missing projects_dir ledger" "absent" "$([ -e "$L" ] && echo present || echo absent)"
run record --projects-dir "$P" --ledger
chk "missing argument rc" "2" "$rc"
chk_has "missing argument stderr" "$err" "ERROR: "
tc_end

# ============================================================================
# TC-14
# Given --ledger を付けず XDG_DATA_HOME を mktemp に向ける（HOME も mktemp）
# When  record
# Then  $XDG_DATA_HOME/dev-crew/decision-ledger.tsv ができ、権限 600。XDG 無しなら $HOME/.local/share/...
# ============================================================================
tc "TC-14: default ledger path honours XDG_DATA_HOME, then HOME/.local/share, with mode 600"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec Q1)"
  ans_line "$TS" toolu_A "$(pair Q1 'A (Recommended)')"
} > "$P/p1/s14.jsonl"
FAKE_HOME="$T/home14"
XDG="$T/xdg14"
mkdir -p "$FAKE_HOME" "$XDG"
out=$(env HOME="$FAKE_HOME" XDG_DATA_HOME="$XDG" bash "$SCRIPT" record --projects-dir "$P" 2>"$T/err.txt")
rc=$?
chk "xdg rc" "0" "$rc"
XL="$XDG/dev-crew/decision-ledger.tsv"
chk "xdg ledger rows" "1" "$(data_count "$XL")"
chk "xdg ledger permission" "600" "$(perm "$XL")"
chk "xdg ledger row" "$(tabline s14 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$XL" s14 2026-12)"
FAKE_HOME2="$T/home14b"
mkdir -p "$FAKE_HOME2"
out=$(env -u XDG_DATA_HOME HOME="$FAKE_HOME2" bash "$SCRIPT" record --projects-dir "$P" 2>"$T/err.txt")
rc=$?
chk "home rc" "0" "$rc"
HL="$FAKE_HOME2/.local/share/dev-crew/decision-ledger.tsv"
chk "home ledger rows" "1" "$(data_count "$HL")"
chk "home ledger permission" "600" "$(perm "$HL")"
tc_end

# ============================================================================
# TC-15
# Given 推奨付きの複数選択の質問（答えが label 2 つ / label 1 つ）と、答えの無い複数選択
# When  record
# Then  前者は multi_select に数え with_rec・took_rec・free_text に入らず、後者は unparsed
# ============================================================================
tc "TC-15: answered multi-select goes to multi_select only; unanswered multi-select is unparsed"
fresh
{
  skill_line
  ask_line "$TS" toolu_M1 "$(q QM1 true 'A (Recommended)' 'B' 'C')"
  ans_line "$TS" toolu_M1 "$(pair QM1 'A (Recommended), B')"
  ask_line "$TS" toolu_M2 "$(q QM2 true 'A (Recommended)' 'B' 'C')"
  ans_line "$TS" toolu_M2 "$(pair QM2 'A (Recommended)')"
} > "$P/p1/s15a.jsonl"
{
  skill_line
  ask_line "$TS" toolu_M3 "$(q QM3 true 'A (Recommended)' 'B' 'C')"
} > "$P/p1/s15b.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "s15a (answered multi-select)" "$(tabline s15a 2026-12 p1 2 2 2 0 0 0 0 0)" "$(row "$L" s15a 2026-12)"
chk "s15b unparsed" "1" "$(col "$L" s15b 2026-12 unparsed)"
chk "s15b with_rec" "0" "$(col "$L" s15b 2026-12 with_rec)"
chk "s15b took_rec" "0" "$(col "$L" s15b 2026-12 took_rec)"
chk "s15b free_text" "0" "$(col "$L" s15b 2026-12 free_text)"
tc_end

# ============================================================================
# TC-16
# Given 台帳に記録済みの session があり、その記録が変わった
#   (a) 答えの行が壊れて質問数は同じ (b) 質問が足されたが別の行が壊れている (c) 壊れた行は無いが質問数が減った
#   さらに台帳に無い session で壊れた行のあるもの (d)
# When  record
# Then  (a)(b)(c) は台帳の行が前の値のまま残り stderr に警告。(d) は読めた分が記録される
# ============================================================================
tc "TC-16: broken or shrunk sessions keep their existing rows; unknown broken sessions are recorded"
fresh
{
  skill_line
  ask_line "$TS" toolu_A1 "$(qrec QA1)"
  ans_line "$TS" toolu_A1 "$(pair QA1 'A (Recommended)')"
  ask_line "$TS" toolu_A2 "$(qrec QA2)"
  ans_line "$TS" toolu_A2 "$(pair QA2 'A (Recommended)')"
} > "$P/p1/s16a.jsonl"
{
  skill_line
  ask_line "$TS" toolu_B1 "$(qrec QB1)"
  ans_line "$TS" toolu_B1 "$(pair QB1 'A (Recommended)')"
} > "$P/p1/s16b.jsonl"
{
  skill_line
  ask_line "$TS" toolu_C1 "$(qrec QC1)"
  ans_line "$TS" toolu_C1 "$(pair QC1 'A (Recommended)')"
  ask_line "$TS" toolu_C2 "$(qrec QC2)"
  ans_line "$TS" toolu_C2 "$(pair QC2 'A (Recommended)')"
} > "$P/p1/s16c.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "first rc" "0" "$rc"
ROW_A=$(tabline s16a 2026-12 p1 2 2 0 0 2 2 0 0)
ROW_B=$(tabline s16b 2026-12 p1 1 1 0 0 1 1 0 0)
ROW_C=$(tabline s16c 2026-12 p1 2 2 0 0 2 2 0 0)
chk "first row a" "$ROW_A" "$(row "$L" s16a 2026-12)"
chk "first row b" "$ROW_B" "$(row "$L" s16b 2026-12)"
chk "first row c" "$ROW_C" "$(row "$L" s16c 2026-12)"
# (a) the answer line breaks: same question count, the classification would become unparsed
{
  skill_line
  ask_line "$TS" toolu_A1 "$(qrec QA1)"
  ans_line "$TS" toolu_A1 "$(pair QA1 'A (Recommended)')"
  ask_line "$TS" toolu_A2 "$(qrec QA2)"
  printf '%s\n' '{"type":"user","broken'
} > "$P/p1/s16a.jsonl"
# (b) a new question is added, but another line is broken
{
  skill_line
  ask_line "$TS" toolu_B1 "$(qrec QB1)"
  ans_line "$TS" toolu_B1 "$(pair QB1 'A (Recommended)')"
  ask_line "$TS" toolu_B2 "$(qrec QB2)"
  ans_line "$TS" toolu_B2 "$(pair QB2 'A (Recommended)')"
  printf '%s\n' '{broken line'
} > "$P/p1/s16b.jsonl"
# (c) no broken line, but fewer questions can be read
{
  skill_line
  ask_line "$TS" toolu_C1 "$(qrec QC1)"
  ans_line "$TS" toolu_C1 "$(pair QC1 'A (Recommended)')"
} > "$P/p1/s16c.jsonl"
# (d) a session that is not in the ledger yet and has a broken line
{
  skill_line
  ask_line "$TS" toolu_D1 "$(qrec QD1)"
  ans_line "$TS" toolu_D1 "$(pair QD1 'A (Recommended)')"
  printf '%s\n' '{broken line'
} > "$P/p1/s16d.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "second rc" "0" "$rc"
chk "second stdout" "recorded: new 1 / updated 0 / kept 3; ledger rows 4" "$out"
chk "(a) row kept" "$ROW_A" "$(row "$L" s16a 2026-12)"
chk "(b) row kept" "$ROW_B" "$(row "$L" s16b 2026-12)"
chk "(c) row kept" "$ROW_C" "$(row "$L" s16c 2026-12)"
chk_has "(a) warning" "$err" "WARN: s16a: kept existing rows"
chk_has "(b) warning" "$err" "WARN: s16b: kept existing rows"
chk_has "(c) warning" "$err" "WARN: s16c: kept existing rows"
chk "(d) recorded" "$(tabline s16d 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s16d 2026-12)"
chk_has "(d) malformed warning" "$err" "WARN: s16d: skipped 1 malformed line(s)"
tc_end

# ============================================================================
# TC-17
# Given 1 つの session に、トップレベルの timestamp が 2026-11-30T23:59Z / 2026-12-01T00:01Z の ask と、
#       トップレベルに timestamp の無い ask
# When  record
# Then  (session, 2026-11)・(session, 2026-12)・(session, unknown) の 3 行
# ============================================================================
tc "TC-17: rows are split by the month of the ask line (missing timestamp -> unknown)"
fresh
{
  skill_line "2026-11-30T23:00:00.000Z"
  ask_line "2026-11-30T23:59:00.000Z" toolu_T1 "$(qrec QT1)"
  ans_line "2026-12-01T00:00:00.000Z" toolu_T1 "$(pair QT1 'A (Recommended)')"
  ask_line "2026-12-01T00:01:00.000Z" toolu_T2 "$(qrec QT2)"
  ans_line "2026-12-01T00:02:00.000Z" toolu_T2 "$(pair QT2 'A (Recommended)')"
  ask_line "" toolu_T3 "$(qrec QT3)"
  ans_line "2026-12-01T00:03:00.000Z" toolu_T3 "$(pair QT3 'A (Recommended)')"
} > "$P/p1/s17.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "data rows" "3" "$(data_count "$L")"
chk "2026-11" "$(tabline s17 2026-11 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s17 2026-11)"
chk "2026-12" "$(tabline s17 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" s17 2026-12)"
chk "unknown" "$(tabline s17 unknown p1 1 1 0 0 1 1 0 0)" "$(row "$L" s17 unknown)"
tc_end

# ============================================================================
# TC-18
# Given ヘッダの違う台帳と、ヘッダは正しいが列の数が違う行を含む台帳
# When  record
# Then  どちらも exit 1（ERROR: ）で、台帳がバイト単位で変わらない
# ============================================================================
tc "TC-18: a broken ledger exits 1 and is left byte-identical"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec Q1)"
  ans_line "$TS" toolu_A "$(pair Q1 'A (Recommended)')"
} > "$P/p1/s18.jsonl"
L_BADHEAD="$T/led$N.badhead.tsv"
L_BADCOLS="$T/led$N.badcols.tsv"
{
  tabline session_id month wrong_header
  tabline s18 2026-12 p1 1 1 0 0 1 1 0 0
} > "$L_BADHEAD"
{
  printf '%s\n' "$HEADER"
  tabline s18 2026-12 p1 1 1 0
} > "$L_BADCOLS"
cp "$L_BADHEAD" "$T/led$N.badhead.orig"
cp "$L_BADCOLS" "$T/led$N.badcols.orig"
run record --projects-dir "$P" --ledger "$L_BADHEAD"
chk "bad header rc" "1" "$rc"
chk_has "bad header stderr" "$err" "ERROR: "
if cmp -s "$T/led$N.badhead.orig" "$L_BADHEAD"; then
  chk "bad header ledger bytes" "same" "same"
else
  chk "bad header ledger bytes" "same" "changed"
fi
run record --projects-dir "$P" --ledger "$L_BADCOLS"
chk "bad columns rc" "1" "$rc"
chk_has "bad columns stderr" "$err" "ERROR: "
if cmp -s "$T/led$N.badcols.orig" "$L_BADCOLS"; then
  chk "bad columns ledger bytes" "same" "same"
else
  chk "bad columns ledger bytes" "same" "changed"
fi
tc_end

# ============================================================================
# TC-R1 (review fix)
# Given 台帳に記録済みの session の答えの行に、UTF-8 として不正なバイトが入った
# When  record
# Then  壊れた行として扱われ、台帳の行は前の値のまま残り、警告が出る
# ============================================================================
tc "TC-R1: invalid UTF-8 bytes count as a malformed line and keep the existing row"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec QR1)"
  ans_line "$TS" toolu_A "$(pair QR1 'A (Recommended)')"
} > "$P/p1/sR1.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "first rc" "0" "$rc"
chk "first row" "$(tabline sR1 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" sR1 2026-12)"
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec QR1)"
  ans_line "$TS" toolu_A "$(pair QR1 'A (Recommended)')" | LC_ALL=C sed $'s/QR1/QR1\377/'
} > "$P/p1/sR1.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "second rc" "0" "$rc"
chk "row kept" "$(tabline sR1 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" sR1 2026-12)"
chk_has "warn" "$err" "WARN: sR1: "
tc_end

# ============================================================================
# TC-R2 (review fix)
# Given 1 回の ask に Q1・Q2 があり、Q1 の自由記述の中に "Q2"="A (Recommended)" という文字列がある
# When  record
# Then  Q2 の答えは本当の位置（', ' の後）の B で数える: took_rec=0 other_option=1 free_text=1
# ============================================================================
tc "TC-R2: a question marker inside another answer's free text is not read as that question's answer"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec Q1)" "$(qrec Q2)"
  ans_line "$TS" toolu_A \
    "$(pair Q1 'example \"Q2\"=\"A (Recommended)\" inside text')" "$(pair Q2 'B')"
} > "$P/p1/sR2.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "row" "$(tabline sR2 2026-12 p1 1 2 0 0 2 0 1 1)" "$(row "$L" sR2 2026-12)"
tc_end

# ============================================================================
# TC-R3 (review fix)
# Given project のディレクトリ名にタブが入っている session
# When  record を 2 回流し、summary を流す
# Then  台帳が読み戻せて、どれも exit 0、行は 1 つ
# ============================================================================
tc "TC-R3: a tab in the project directory name does not corrupt the ledger"
fresh
mkdir -p "$P/tab"$'\t'"dir"
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec QR3)"
  ans_line "$TS" toolu_A "$(pair QR3 'A (Recommended)')"
} > "$P/tab"$'\t'"dir/sR3.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "first rc" "0" "$rc"
run record --projects-dir "$P" --ledger "$L"
chk "second rc" "0" "$rc"
chk "data rows" "1" "$(data_count "$L")"
run summary --ledger "$L"
chk "summary rc" "0" "$rc"
tc_end

# ============================================================================
# TC-R4 (review fix)
# Given 本文に閉じタグの無い '<command-name>/dev-crew:spec' を含むだけの session（ask あり）
# When  record
# Then  dev-crew を使った session と判定されず、行が無い
# ============================================================================
tc "TC-R4: an unclosed <command-name>/dev-crew: string does not mark a dev-crew session"
fresh
{
  printf '{"type":"user","isSidechain":false,"timestamp":"%s","message":{"role":"user","content":"sample <command-name>/dev-crew:spec without a closing tag"}}\n' "$TS"
  ask_line "$TS" toolu_A "$(qrec QR4)"
  ans_line "$TS" toolu_A "$(pair QR4 'A (Recommended)')"
} > "$P/p1/sR4.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "data rows" "0" "$(data_count "$L")"
tc_end

# ============================================================================
# TC-R5 (review fix)
# Given tool_use の id と tool_result の tool_use_id が JSON の配列になっている行と、普通の ask
# When  record
# Then  exit 0 で、型の壊れた行は壊れた行として警告に数え、普通の ask は記録される
# ============================================================================
tc "TC-R5: non-string tool ids are skipped as malformed instead of aborting the run"
fresh
{
  skill_line
  printf '{"type":"assistant","isSidechain":false,"timestamp":"%s","message":{"role":"assistant","content":[{"type":"tool_use","id":[],"name":"AskUserQuestion","input":{"questions":[]}}]}}\n' "$TS"
  printf '{"type":"user","isSidechain":false,"timestamp":"%s","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":[],"content":"x"}]}}\n' "$TS"
  ask_line "$TS" toolu_A "$(qrec QR5)"
  ans_line "$TS" toolu_A "$(pair QR5 'A (Recommended)')"
} > "$P/p1/sR5.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "row" "$(tabline sR5 2026-12 p1 1 1 0 0 1 1 0 0)" "$(row "$L" sR5 2026-12)"
chk_has "warn" "$err" "WARN: sR5: skipped 2 malformed line(s)"
tc_end

# ============================================================================
# TC-R6 (review fix)
# Given 1 問目の答えの後に 'selected preview:' と複数行のブロック（最後の行が ')' で終わる）が付き、
#       続けて ', "Q2"="B (Recommended)"' が来る（実データの形）
# When  record
# Then  2 問目が took_rec に数えられる（次の質問の前が '", ' でなくても答えを見つける）
# ============================================================================
tc "TC-R6: an answer after a multi-line selected-preview block is still found"
fresh
{
  skill_line
  ask_line "$TS" toolu_A "$(qrec Q1)" "$(q Q2 false 'A' 'B (Recommended)')"
  ans_line "$TS" toolu_A \
    '\"Q1\"=\"A (Recommended)\" selected preview:\nline one\nline two (note)' "$(pair Q2 'B (Recommended)')"
} > "$P/p1/sR6.jsonl"
run record --projects-dir "$P" --ledger "$L"
chk "rc" "0" "$rc"
chk "row" "$(tabline sR6 2026-12 p1 1 2 0 0 2 2 0 0)" "$(row "$L" sR6 2026-12)"
tc_end

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
