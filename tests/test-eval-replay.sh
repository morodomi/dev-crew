#!/bin/bash
# test-eval-replay.sh - 事故のセットを過去の commit に再生する scripts/eval-replay.sh の契約
#
# 実物の履歴には依存しない。各 TC は mktemp -d の下に一時 repo を作り、
# 欠陥のある版(pre)、直した版とテスト(fix)、さらに後の版の 3 commit を積んでから再生する。
# 一時 repo のテストは lib.txt が good なら PASS、そうでなければ FAIL の行を出す小さな bash。
#
# TC-01:  pre で欠陥、fix で直した repo を再生すると 発火 で exit 0
# TC-01b: ID の無い FAIL の行(空白を含む診断文)でも 発火
# TC-02:  pre でもテストが通るなら 発火せず で exit 1
# TC-03:  pre で落ちるが FAIL の行に fires の断片が無い(準備の失敗)なら 判定できない
# TC-03b: 同じ TC の ID が別の診断文で落ちる場合は 判定できない
# TC-03c: 別のテストの FAIL の行にだけ断片が出る場合は 判定できない
# TC-04:  fix でもテストが落ちるなら 判定できない
# TC-05:  repo に無い commit は 判定できない(発火に数えない)
# TC-06:  tests が - のケースは 対象外、発火と合わせて exit 0
# TC-07:  TC-R1 の断片は TC-R16 の行に一致しない
# TC-08:  --check は pre・fix・今の tree で検査を流し、rc 1 だけを発火にする
# TC-08b: 存在しないコマンド(127)と構文エラー(2)は 判定できない
# TC-08c: --check の checkout は履歴付きで、元の repo の refs と worktree を変えない
# TC-08d: --expect-out は rc 1 で断片が無い版を 判定できない にする
# TC-09:  引数の誤りとセットの書式の誤りは exit 2 と Usage/ERROR の行
# TC-10:  --case は 1 件だけ再生し、知らない id は exit 2
# TC-11:  git の環境変数と CDPATH を設定しても TC-01 と同じ結果
# TC-12:  pre に弱い版の同じテストがあっても fix の版で流して 発火
# TC-13:  docs/evals/incidents.tsv の書式
# TC-14:  先頭の語が FAIL の行だけを照合する
# TC-15:  --check は pre と fix を独立に判定する
# TC-16:  --case は文字列として比べる
# TC-17:  不正な fires は再生の前に exit 2
# TC-18:  親が通常ファイルのケースは 判定できない で後続へ進む
# TC-19:  連続ドットのファイル名は通し、.. の要素を持つパスだけ拒否する
# TC-20:  改行を含む --expect-out は exit 2
# TC-21:  clone の外を指すシンボリックリンクへは書かない
#
# `cmd | grep -q` は pipefail 下で使わず、>/dev/null か変数経由で照合する。

set -uo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

SCRIPT="$BASE_DIR/scripts/eval-replay.sh"
INC="$BASE_DIR/docs/evals/incidents.tsv"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/eval-replay-test.XXXXXX")"
trap 'rm -rf "$TMPROOT"' EXIT

TAB=$'\t'
R_FIRE="発火"
R_NOFIRE="発火せず"
R_UNK="判定できない"
R_NA="対象外"

# --- TC 単位の判定 ---------------------------------------------------------
TC_OK=1
TC_WHY=""
begin() { TC_OK=1; TC_WHY=""; }
check() { # actual expected description
  if [ "$1" != "$2" ]; then
    TC_OK=0
    TC_WHY="$TC_WHY [$3: got '$1' want '$2']"
  fi
}
finish() { if [ "$TC_OK" -eq 1 ]; then pass "$1"; else fail "$1$TC_WHY"; fi; }

# --- 一時 repo の作成 ------------------------------------------------------
gc() { # dir git-args...
  local d="$1"
  shift
  git -C "$d" -c user.name=t -c user.email=t@example.invalid \
    -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"
}

mk_test() { # FAIL の行の本文
  cat <<EOF
#!/bin/bash
cd "\$(dirname "\$0")/.." || exit 1
if [ "\$(cat lib.txt)" = good ]; then echo "PASS ok"; exit 0; fi
echo "FAIL $1"
exit 1
EOF
}

# build_repo <dir> <pre の lib.txt> <fix の lib.txt>
# 任意の環境変数: PRE_TEST(pre に置く test-a.sh)、FIX_TEST(fix の test-a.sh)、
#   FIX_TEST_B(fix の test-b.sh)、FIX_INPUT=1(fix で input.txt を足す)
# 結果は PRE / FIX / LATER に入る。
PRE=""
FIX=""
LATER=""
build_repo() {
  local d="$1"
  mkdir -p "$d/tests"
  git init -q "$d"
  printf '%s\n' "$2" > "$d/lib.txt"
  if [ -n "${PRE_TEST:-}" ]; then
    printf '%s\n' "$PRE_TEST" > "$d/tests/test-a.sh"
  fi
  if [ -n "${PRE_HOOK:-}" ]; then
    "$PRE_HOOK" "$d"
  fi
  gc "$d" add -A >/dev/null 2>&1
  gc "$d" commit -q -m pre >/dev/null 2>&1
  PRE="$(git -C "$d" rev-parse HEAD)"

  printf '%s\n' "$3" > "$d/lib.txt"
  if [ -n "${FIX_HOOK:-}" ]; then
    "$FIX_HOOK" "$d"
  fi
  if [ -n "${FIX_TEST:-}" ]; then
    printf '%s\n' "$FIX_TEST" > "$d/tests/test-a.sh"
  else
    mk_test 'TC-A1: value wrong' > "$d/tests/test-a.sh"
  fi
  if [ -n "${FIX_TEST_B:-}" ]; then
    printf '%s\n' "$FIX_TEST_B" > "$d/tests/test-b.sh"
  fi
  if [ -n "${FIX_INPUT:-}" ]; then
    printf 'data\n' > "$d/input.txt"
  fi
  gc "$d" add -A >/dev/null 2>&1
  gc "$d" commit -q -m fix >/dev/null 2>&1
  FIX="$(git -C "$d" rev-parse HEAD)"

  printf 'later\n' > "$d/later.txt"
  gc "$d" add -A >/dev/null 2>&1
  gc "$d" commit -q -m later >/dev/null 2>&1
  LATER="$(git -C "$d" rev-parse HEAD)"

  unset PRE_TEST FIX_TEST FIX_TEST_B FIX_INPUT PRE_HOOK FIX_HOOK
}

write_set() { printf 'id\tsource\tpre\tfix\ttests\tfires\texpect\n' > "$1"; }
add_row() { # file id pre fix tests fires
  printf '%s\tconsumer\t%s\t%s\t%s\t%s\texpected finding\n' "$2" "$3" "$4" "$5" "$6" >> "$1"
}

# --- 実行と照合 ------------------------------------------------------------
OUT=""
ERR=""
RC=0
run_replay() {
  local errf="$TMPROOT/err.$RANDOM.$RANDOM"
  RC=0
  OUT="$(bash "$SCRIPT" "$@" 2>"$errf")" || RC=$?
  ERR="$(cat "$errf" 2>/dev/null)"
}

result_of() { # id
  printf '%s\n' "$OUT" | awk -F'\t' -v id="$1" '$1==id{print $2}'
}
line_of() { # id
  printf '%s\n' "$OUT" | awk -F'\t' -v id="$1" '$1==id'
}
err_has_usage() {
  if printf '%s\n' "$ERR" | grep -E '^(Usage:|ERROR:)' >/dev/null; then
    echo yes
  else
    echo no
  fi
}

# 基本の repo(pre: bad、fix: good)と、c1 だけのセットを作る
basic_case() { # dir
  local d="$1"
  build_repo "$d/repo" bad good
  write_set "$d/set.tsv"
  add_row "$d/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
}

echo "=== eval-replay ==="

# TC-01
# Given: pre で欠陥、fix で直しテストを足した repo と、fires を持つセット
# When:  再生する
# Then:  そのケースが 発火 で exit 0
begin
D="$TMPROOT/tc01"; mkdir -p "$D"
basic_case "$D"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_FIRE" "c1 result"
check "$RC" "0" "exit code"
finish "TC-01: 直す前で落ち直した後で通るケースは 発火"

# TC-01b
# Given: ID の無い FAIL の行(空白を含む診断文)と、その診断文を断片にした fires
# When:  再生する
# Then:  発火
begin
D="$TMPROOT/tc01b"; mkdir -p "$D"
FIX_TEST="$(mk_test 'path breaks with a space')"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::path breaks with a space"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_FIRE" "c1 result"
check "$RC" "0" "exit code"
finish "TC-01b: ID の無い FAIL の行でも断片で 発火"

# TC-02
# Given: pre でもテストが通るケース(lib.txt が最初から good)
# When:  再生する
# Then:  発火せず で exit 1
begin
D="$TMPROOT/tc02"; mkdir -p "$D"
build_repo "$D/repo" good good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_NOFIRE" "c1 result"
check "$RC" "1" "exit code"
finish "TC-02: 直す前でも通るケースは 発火せず で exit 1"

# TC-03
# Given: pre で落ちるが FAIL の行に fires の断片が無いケース(準備の失敗)
# When:  再生する
# Then:  判定できない で exit 1
begin
D="$TMPROOT/tc03"; mkdir -p "$D"
FIX_TEST="$(mk_test 'setup broken')"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "c1 result"
check "$RC" "1" "exit code"
finish "TC-03: 断片が FAIL の行に無い落ち方は 判定できない"

# TC-03b
# Given: pre で fires と同じ TC の ID が別の診断文(TC-A1: setup failed)で落ちるケース
# When:  再生する
# Then:  判定できない
begin
D="$TMPROOT/tc03b"; mkdir -p "$D"
FIX_TEST="$(mk_test 'TC-A1: setup failed')"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "c1 result"
finish "TC-03b: 同じ ID の別の理由の失敗は 判定できない"

# TC-03c
# Given: fires のテストのパスと違うテストの FAIL の行にだけ断片が出るケース
# When:  再生する
# Then:  判定できない
begin
D="$TMPROOT/tc03c"; mkdir -p "$D"
FIX_TEST="$(mk_test 'other thing')"
FIX_TEST_B="$(mk_test 'TC-B1: value wrong')"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh tests/test-b.sh" "tests/test-a.sh::TC-B1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "c1 result"
finish "TC-03c: 別のテストの FAIL の行にだけ出る断片は 判定できない"

# TC-04
# Given: fix でもテストが落ちるケース(fix の lib.txt も bad)
# When:  再生する
# Then:  判定できない で exit 1
begin
D="$TMPROOT/tc04"; mkdir -p "$D"
build_repo "$D/repo" bad bad
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "c1 result"
check "$RC" "1" "exit code"
finish "TC-04: 直した後でも落ちるケースは 判定できない"

# TC-05
# Given: repo に無い commit を pre に書いたケース
# When:  再生する
# Then:  判定できない(発火に数えない)で exit 1
begin
D="$TMPROOT/tc05"; mkdir -p "$D"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "0123456789abcdef0123456789abcdef01234567" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "c1 result"
check "$RC" "1" "exit code"
finish "TC-05: repo に無い commit は 判定できない で exit 1"

# TC-06
# Given: tests が - のケースと発火するケース
# When:  再生する
# Then:  前者が 対象外、後者が 発火、全体は exit 0
begin
D="$TMPROOT/tc06"; mkdir -p "$D"
basic_case "$D"
add_row "$D/set.tsv" na "$PRE" "$FIX" "-" "-"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of na)" "$R_NA" "na result"
check "$(result_of c1)" "$R_FIRE" "c1 result"
check "$RC" "0" "exit code"
finish "TC-06: tests が - は 対象外、発火と合わせて exit 0"

# TC-07
# Given: fires=TC-R1 で、pre の FAIL の行には TC-R16 だけが出るケース(と TC-R16 を求める対照)
# When:  再生する
# Then:  前者は 判定できない、対照は 発火
begin
D="$TMPROOT/tc07"; mkdir -p "$D"
FIX_TEST="$(mk_test 'TC-R16: value wrong')"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" prefix "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-R1"
add_row "$D/set.tsv" exact "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-R16"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of prefix)" "$R_UNK" "prefix result"
check "$(result_of exact)" "$R_FIRE" "exact result"
finish "TC-07: 前方一致の ID は一致にしない"

# TC-08
# Given: pre で exit 1 になり fix と今で通る検査と、どこでも exit 1 になる検査
# When:  --check で流す
# Then:  前者は pre だけ発火、後者は pre・fix・今のすべてで発火、どちらも exit 0
begin
D="$TMPROOT/tc08"; mkdir -p "$D"
basic_case "$D"
run_replay "$D/repo" "$D/set.tsv" --check 'test "$(cat lib.txt)" = good || exit 1'
check "$(line_of c1)" "c1${TAB}pre=${R_FIRE}${TAB}fix=${R_NOFIRE}" "c1 line (fixed check)"
check "$(line_of current)" "current${TAB}${R_NOFIRE}" "current line (fixed check)"
check "$RC" "0" "exit code (fixed check)"
run_replay "$D/repo" "$D/set.tsv" --check 'exit 1'
check "$(line_of c1)" "c1${TAB}pre=${R_FIRE}${TAB}fix=${R_FIRE}" "c1 line (always fail)"
check "$(line_of current)" "current${TAB}${R_FIRE}" "current line (always fail)"
check "$RC" "0" "exit code (always fail)"
finish "TC-08: --check は rc 1 だけを発火にし、正常に流れたら exit 0"

# TC-08b
# Given: 存在しないコマンド(rc 127)と構文エラー(rc 2)の検査
# When:  --check で流す
# Then:  どの版も 判定できない
begin
D="$TMPROOT/tc08b"; mkdir -p "$D"
basic_case "$D"
run_replay "$D/repo" "$D/set.tsv" --check 'no_such_command_for_eval_replay_test'
check "$(line_of c1)" "c1${TAB}pre=${R_UNK}${TAB}fix=${R_UNK}" "c1 line (rc 127)"
check "$(line_of current)" "current${TAB}${R_UNK}" "current line (rc 127)"
run_replay "$D/repo" "$D/set.tsv" --check 'if then'
check "$(line_of c1)" "c1${TAB}pre=${R_UNK}${TAB}fix=${R_UNK}" "c1 line (rc 2)"
check "$(line_of current)" "current${TAB}${R_UNK}" "current line (rc 2)"
finish "TC-08b: 起動や構文の失敗は発火に数えない"

# TC-08c
# Given: git rev-parse HEAD を記録する検査
# When:  --check で流す
# Then:  pre と fix の commit が記録され、元の repo の refs と worktree 一覧は変わらない
begin
D="$TMPROOT/tc08c"; mkdir -p "$D"
basic_case "$D"
LOG="$D/head.log"
: > "$LOG"
BEFORE="$(git -C "$D/repo" for-each-ref; git -C "$D/repo" worktree list)"
run_replay "$D/repo" "$D/set.tsv" --check "git rev-parse HEAD >> \"$LOG\"; exit 0"
AFTER="$(git -C "$D/repo" for-each-ref; git -C "$D/repo" worktree list)"
if grep -F "$PRE" "$LOG" >/dev/null; then HAS_PRE=yes; else HAS_PRE=no; fi
if grep -F "$FIX" "$LOG" >/dev/null; then HAS_FIX=yes; else HAS_FIX=no; fi
check "$HAS_PRE" "yes" "pre commit logged"
check "$HAS_FIX" "yes" "fix commit logged"
check "$AFTER" "$BEFORE" "refs and worktrees unchanged"
check "$RC" "0" "exit code"
finish "TC-08c: 履歴付きの checkout で git を使う検査が過去の版で動き、元の repo を変えない"

# TC-08d
# Given: 入力が無いと not found、あると record missing を出して、どちらも rc 1 になる検査と --expect-out
# When:  fix で input.txt が増える repo に --check で流す
# Then:  入力が無い pre は 判定できない、指摘を出した fix と今は 発火
begin
D="$TMPROOT/tc08d"; mkdir -p "$D"
FIX_INPUT=1
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv" --check 'if [ -f input.txt ]; then echo "record missing"; else echo "not found"; fi; exit 1' --expect-out 'record missing'
check "$(line_of c1)" "c1${TAB}pre=${R_UNK}${TAB}fix=${R_FIRE}" "c1 line"
check "$(line_of current)" "current${TAB}${R_FIRE}" "current line"
finish "TC-08d: --expect-out の断片が無い rc 1 は 判定できない"

# TC-09
# Given: 引数が足りない、セットのファイルが無い、ヘッダが無い、列の数が違う行、知らないオプション
# When:  実行する
# Then:  それぞれ exit 2 と Usage か ERROR の行
begin
D="$TMPROOT/tc09"; mkdir -p "$D"
basic_case "$D"

run_replay
check "$RC" "2" "no args rc"
check "$(err_has_usage)" "yes" "no args message"

run_replay "$D/repo"
check "$RC" "2" "one arg rc"
check "$(err_has_usage)" "yes" "one arg message"

run_replay "$D/repo" "$D/missing.tsv"
check "$RC" "2" "missing set rc"
check "$(err_has_usage)" "yes" "missing set message"

printf 'c1\tconsumer\t%s\t%s\ttests/test-a.sh\ttests/test-a.sh::TC-A1: value wrong\te\n' "$PRE" "$FIX" > "$D/nohdr.tsv"
run_replay "$D/repo" "$D/nohdr.tsv"
check "$RC" "2" "no header rc"
check "$(err_has_usage)" "yes" "no header message"

printf 'id\tsource\tpre\tfix\ttests\tfires\n' > "$D/badhdr.tsv"
run_replay "$D/repo" "$D/badhdr.tsv"
check "$RC" "2" "wrong header rc"
check "$(err_has_usage)" "yes" "wrong header message"

write_set "$D/badcols.tsv"
printf 'c1\tconsumer\t%s\t%s\ttests/test-a.sh\ttests/test-a.sh::TC-A1: value wrong\n' "$PRE" "$FIX" >> "$D/badcols.tsv"
run_replay "$D/repo" "$D/badcols.tsv"
check "$RC" "2" "6 columns rc"
check "$(err_has_usage)" "yes" "6 columns message"

run_replay "$D/repo" "$D/set.tsv" --bogus
check "$RC" "2" "unknown option rc"
check "$(err_has_usage)" "yes" "unknown option message"
finish "TC-09: 引数とセットの書式の誤りは exit 2 で理由を出す"

# TC-10
# Given: 2 件のセットと --case
# When:  存在する id と存在しない id を指定する
# Then:  前者はその 1 件だけを再生し、後者は exit 2
begin
D="$TMPROOT/tc10"; mkdir -p "$D"
basic_case "$D"
add_row "$D/set.tsv" c2 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv" --case c2
check "$(printf '%s\n' "$OUT" | awk 'NF{n++} END{print n+0}')" "1" "line count"
check "$(result_of c2)" "$R_FIRE" "c2 result"
check "$(result_of c1)" "" "c1 absent"
check "$RC" "0" "exit code"
run_replay "$D/repo" "$D/set.tsv" --case nope
check "$RC" "2" "unknown id rc"
check "$(err_has_usage)" "yes" "unknown id message"
finish "TC-10: --case はその 1 件だけを処理し、知らない id は exit 2"

# TC-11
# Given: GIT_DIR・GIT_WORK_TREE・GIT_OBJECT_DIRECTORY・GIT_CONFIG_GLOBAL(壊れた設定)・CDPATH を設定した環境
# When:  再生する
# Then:  TC-01 と同じ結果
begin
D="$TMPROOT/tc11"; mkdir -p "$D"
basic_case "$D"
printf '[core\n\tbroken = \n[[[\n' > "$D/badconfig"
ERRF="$D/err"
RC=0
OUT="$(env GIT_DIR="$D/nonexistent-gitdir" GIT_WORK_TREE="$D/nonexistent-worktree" \
  GIT_OBJECT_DIRECTORY=/dev/null GIT_CONFIG_GLOBAL="$D/badconfig" CDPATH="$TMPROOT:$D" \
  bash "$SCRIPT" "$D/repo" "$D/set.tsv" 2>"$ERRF")" || RC=$?
check "$(result_of c1)" "$R_FIRE" "c1 result"
check "$RC" "0" "exit code"
finish "TC-11: git の環境変数と CDPATH に左右されない"

# TC-12
# Given: pre に弱い版(常に PASS)の同じテストがあり、fix で強くした repo
# When:  再生する
# Then:  fix の版で流して 発火(pre の弱い版では流さない)
begin
D="$TMPROOT/tc12"; mkdir -p "$D"
PRE_TEST=$'#!/bin/bash\necho "PASS TC-A1"\nexit 0'
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_FIRE" "c1 result"
check "$RC" "0" "exit code"
finish "TC-12: pre の弱い版でなく fix の版のテストで再生する"

# TC-13
# Given: docs/evals/incidents.tsv
# When:  書式を確かめる
# Then:  ヘッダと 7 列、id の重複なし、source、行数 8、i291 だけが対象外、tests と fires の形
inc_awk() {
  if [ -f "$INC" ]; then awk -F'\t' "$1" "$INC"; else echo "missing"; fi
}
begin
if [ -f "$INC" ]; then check "$(head -n1 "$INC")" "id${TAB}source${TAB}pre${TAB}fix${TAB}tests${TAB}fires${TAB}expect" "header"; else check "missing" "present" "file"; fi
check "$(inc_awk 'NF!=7{n++} END{print n+0}')" "0" "rows with column count != 7"
check "$(inc_awk 'NR>1{c[$1]++} END{for(k in c) if(c[k]>1) n++; print n+0}')" "0" "duplicate ids"
check "$(inc_awk 'NR>1 && $2!="consumer" && $2!="post-release"{n++} END{print n+0}')" "0" "bad source"
check "$(inc_awk 'END{print NR-1}')" "8" "row count"
check "$(inc_awk 'NR>1 && $5=="-"{printf "%s ", $1} END{print ""}')" "i291 " "ids with tests -"
check "$(inc_awk 'NR>1 && $5=="-" && $6!="-"{n++} END{print n+0}')" "0" "tests - rows with fires"
check "$(inc_awk 'NR>1 && $5!="-"{m=split($5,t," "); for(i=1;i<=m;i++) if(index(t[i],"tests/test-")!=1) n++} END{print n+0}')" "0" "tests path prefix"
check "$(inc_awk 'NR>1 && $5!="-"{p=split($6,f,";"); if(p<1) n++; for(i=1;i<=p;i++){x=index(f[i],"::"); if(x==0){n++; continue} left=substr(f[i],1,x-1); if(index(" " $5 " ", " " left " ")==0) n++}} END{print n+0}')" "0" "fires pairs"
finish "TC-13: docs/evals/incidents.tsv の書式"

mk_test_raw() { # pre で出す行を出力するシェルの 1 行
  cat <<EOF
#!/bin/bash
cd "\$(dirname "\$0")/.." || exit 1
if [ "\$(cat lib.txt)" = good ]; then echo "PASS ok"; exit 0; fi
$1
exit 1
EOF
}

mk_test_deep() {
  cat <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/../.." || exit 1
if [ "$(cat lib.txt)" = good ]; then echo "PASS ok"; exit 0; fi
echo "FAIL TC-D1: deep"
exit 1
EOF
}

MISSING="0123456789abcdef0123456789abcdef01234567"

# TC-14
# Given: pre の出力が `PASS TC-A1: value wrong (previously FAIL)` と `FAIL TC-A2: setup failed`(rc 1)
# When:  fires=TC-A1: value wrong で再生する
# Then:  行の先頭の語が FAIL でない行は照合しないので 判定できない で exit 1。
#        先頭に空白と色が付いた FAIL の行は照合対象のまま 発火
begin
D="$TMPROOT/tc14"; mkdir -p "$D"
FIX_TEST="$(mk_test_raw 'echo "PASS TC-A1: value wrong (previously FAIL)"; echo "FAIL TC-A2: setup failed"')"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "c1 result"
check "$RC" "1" "exit code"
D="$TMPROOT/tc14b"; mkdir -p "$D"
FIX_TEST="$(mk_test_raw "printf '\\033[31m  FAIL\\033[0m TC-A1: value wrong\\n'")"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_FIRE" "indented colored FAIL result"
finish "TC-14: 行の先頭の語が FAIL の行だけを照合する"

# TC-15
# Given: --check で pre の commit だけ無いセットと、fix の commit だけ無いセット(検査は exit 0)
# When:  --check で流す
# Then:  無い側だけ 判定できない、実在する側は検査の結果(発火せず)
begin
D="$TMPROOT/tc15"; mkdir -p "$D"
build_repo "$D/repo" bad good
write_set "$D/set1.tsv"
add_row "$D/set1.tsv" c1 "$MISSING" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set1.tsv" --check 'exit 0'
check "$(line_of c1)" "c1${TAB}pre=${R_UNK}${TAB}fix=${R_NOFIRE}" "pre missing"
write_set "$D/set2.tsv"
add_row "$D/set2.tsv" c1 "$PRE" "$MISSING" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set2.tsv" --check 'exit 0'
check "$(line_of c1)" "c1${TAB}pre=${R_NOFIRE}${TAB}fix=${R_UNK}" "fix missing"
finish "TC-15: --check は pre と fix を独立に判定する"

# TC-16
# Given: id が 1 の行
# When:  --case 01 と --case 1e0(数値では等しい文字列)と --case 1 を指定する
# Then:  前 2 つは exit 2 と ERROR の行で出力なし、--case 1 は 発火
begin
D="$TMPROOT/tc16"; mkdir -p "$D"
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" 1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
for cid in 01 1e0; do
  run_replay "$D/repo" "$D/set.tsv" --case "$cid"
  check "$RC" "2" "--case $cid rc"
  check "$(err_has_usage)" "yes" "--case $cid message"
  check "$OUT" "" "--case $cid stdout"
done
run_replay "$D/repo" "$D/set.tsv" --case 1
check "$(result_of 1)" "$R_FIRE" "--case 1 result"
finish "TC-16: --case は文字列として比べる"

# TC-17
# Given: 不正な fires(:: が無い・断片が空・パスが tests に無い・tests が - で fires が - でない・tests が - でなく fires が - か空)の行
# When:  再生する
# Then:  再生を始める前に exit 2 と行番号付きの ERROR の行で、stdout は空
begin
D="$TMPROOT/tc17"; mkdir -p "$D"
build_repo "$D/repo" bad good
for v in \
  'tests/test-a.sh|tests/test-a.sh' \
  'tests/test-a.sh|tests/test-a.sh::' \
  'tests/test-a.sh|tests/other.sh::x' \
  '-|tests/test-a.sh::x' \
  'tests/test-a.sh|-' \
  'tests/test-a.sh|'; do
  vt="${v%%|*}"
  vf="${v#*|}"
  write_set "$D/set.tsv"
  add_row "$D/set.tsv" bad "$PRE" "$FIX" "$vt" "$vf"
  add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
  run_replay "$D/repo" "$D/set.tsv"
  check "$RC" "2" "[$v] rc"
  check "$(err_has_usage)" "yes" "[$v] message"
  case "$ERR" in
    *"line 2"*) ;;
    *) TC_OK=0; TC_WHY="$TC_WHY [[$v] no line number in: $ERR]" ;;
  esac
  check "$OUT" "" "[$v] stdout"
done
finish "TC-17: 不正な fires は再生の前に exit 2"

# TC-18
# Given: pre ではテストのパスの親(tests/sub)が通常ファイルで、fix ではディレクトリになる行(c1)と、普通の行(c2)
# When:  再生する
# Then:  c1 は 判定できない、後ろの c2 も出力されて 発火、全体は exit 1
pre_hook18() { printf 'x\n' > "$1/tests/sub"; }
fix_hook18() { rm "$1/tests/sub"; mkdir "$1/tests/sub"; mk_test_deep > "$1/tests/sub/test-a.sh"; }
begin
D="$TMPROOT/tc18"; mkdir -p "$D"
PRE_HOOK=pre_hook18
FIX_HOOK=fix_hook18
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/sub/test-a.sh" "tests/sub/test-a.sh::TC-D1: deep"
add_row "$D/set.tsv" c2 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "c1 result"
check "$(result_of c2)" "$R_FIRE" "c2 result"
check "$RC" "1" "exit code"
finish "TC-18: 親が通常ファイルのケースは 判定できない で、後続のケースへ進む"

# TC-19
# Given: ファイル名に .. が連続する tests/test-v1..v2.sh と、tests/../x.sh、../x.sh
# When:  再生する
# Then:  連続ドットのファイル名は通常どおり 発火、.. の要素を持つ 2 つは パスが不正 で 判定できない
fix_hook19() { mk_test 'TC-A1: value wrong' > "$1/tests/test-v1..v2.sh"; }
begin
D="$TMPROOT/tc19"; mkdir -p "$D"
FIX_HOOK=fix_hook19
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" dots "$PRE" "$FIX" "tests/test-v1..v2.sh" "tests/test-v1..v2.sh::TC-A1: value wrong"
add_row "$D/set.tsv" up1 "$PRE" "$FIX" "tests/../x.sh" "tests/../x.sh::foo"
add_row "$D/set.tsv" up2 "$PRE" "$FIX" "../x.sh" "../x.sh::foo"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of dots)" "$R_FIRE" "dots result"
check "$(result_of up1)" "$R_UNK" "up1 result"
check "$(result_of up2)" "$R_UNK" "up2 result"
check "$(line_of up1 | awk -F'\t' '{print ($3 ~ /パスが不正/) ? "yes" : "no"}')" "yes" "up1 detail"
check "$(line_of up2 | awk -F'\t' '{print ($3 ~ /パスが不正/) ? "yes" : "no"}')" "yes" "up2 detail"
finish "TC-19: 連続ドットのファイル名は通し、.. の要素を持つパスだけ拒否する"

# TC-20
# Given: 改行を含む --expect-out
# When:  --check と一緒に実行する
# Then:  exit 2 と ERROR の行で、stdout は空
begin
D="$TMPROOT/tc20"; mkdir -p "$D"
basic_case "$D"
run_replay "$D/repo" "$D/set.tsv" --check 'echo a; exit 1' --expect-out $'a\nb'
check "$RC" "2" "rc"
check "$(err_has_usage)" "yes" "message"
check "$OUT" "" "stdout"
finish "TC-20: 改行を含む --expect-out は引数の誤り"

# TC-21
# Given: pre の commit で tests が clone の外を指すシンボリックリンク(a)、tests/test-a.sh が外のファイルを指すリンク(b)
# When:  再生する
# Then:  判定できない で、clone の外のファイルの中身は変わらない
OUTSIDE=""
pre_hook21a() { rm -rf "$1/tests"; ln -s "$OUTSIDE" "$1/tests"; }
fix_hook21a() { rm "$1/tests"; mkdir "$1/tests"; }
pre_hook21b() { ln -s "$OUTSIDE/victim.txt" "$1/tests/test-a.sh"; }
fix_hook21b() { rm "$1/tests/test-a.sh"; }
begin
D="$TMPROOT/tc21a"; mkdir -p "$D"
OUTSIDE="$D/outside"; mkdir -p "$OUTSIDE"
printf 'ORIGINAL\n' > "$OUTSIDE/test-a.sh"
PRE_HOOK=pre_hook21a
FIX_HOOK=fix_hook21a
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "dir link result"
check "$(cat "$OUTSIDE/test-a.sh")" "ORIGINAL" "dir link outside file"
D="$TMPROOT/tc21b"; mkdir -p "$D"
OUTSIDE="$D/outside"; mkdir -p "$OUTSIDE"
printf 'ORIGINAL\n' > "$OUTSIDE/victim.txt"
PRE_HOOK=pre_hook21b
FIX_HOOK=fix_hook21b
build_repo "$D/repo" bad good
write_set "$D/set.tsv"
add_row "$D/set.tsv" c1 "$PRE" "$FIX" "tests/test-a.sh" "tests/test-a.sh::TC-A1: value wrong"
run_replay "$D/repo" "$D/set.tsv"
check "$(result_of c1)" "$R_UNK" "file link result"
check "$(cat "$OUTSIDE/victim.txt")" "ORIGINAL" "file link outside file"
finish "TC-21: clone の外を指すシンボリックリンクへは書かない"

echo ""
echo "=== Summary ==="
echo "PASS: $PASS  FAIL: $FAIL"
[ "$FAIL" -eq 0 ]
