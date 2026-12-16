#!/bin/bash
# test-eval-agent.sh - 事故をエージェントに直させて採点する scripts/eval-agent.sh の契約
#
# 本物の claude は流さない。--claude に偽の claude（stub）を渡す。stub は起動の時点の状態
# （引数、作業ツリーの中身、fix に届くか）を STUB_DIR に記録し、STUB_MODE のとおりにファイルを書き、
# 指示された JSON を出す。fixture は mktemp の下の一時 repo で、pre は scripts/x.sh が bad を返し、
# fix は good を返す版と強いテスト（AGENTS.md と mktemp -d も使う）を持つ。
#
# out は /tmp の下に置く。採点の sandbox はユーザーごとの一時領域（macOS の mktemp -d の行き先）を
# 書き込み可にするので、eval-agent.sh はその中の out を拒む（TC-14）。
#
# TC-01: 直すと 直った、費用と turns は JSON の値
# TC-02: 直さないと 直らず、残った断片=1/1
# TC-03: 構文エラーで FAIL の行を出さずに落ちても 直らず（断片は 0/1）
# TC-04: with は当時の文面の plugin と制限の引数を渡し、settings.json を外す
# TC-05: without は CLAUDE.md・AGENTS.md・.claude を消し、採点の前に戻す
# TC-06: エージェントに fix が見えず、テストを書き換えても採点は fix の版
# TC-07: out の祖先に CLAUDE.md / AGENTS.md があれば claude を起動しない
# TC-08: 起動・出力・入力の異常は 判定できない、tests が - なら 対象外
# TC-09: repo_root の作業ツリーは変わらない
# TC-11: 引数の誤りは exit 2
# TC-12: 保存する diff はエージェントの変更だけ（未追跡と commit を含む）
# TC-13: 採点のテストは grade の外と artifacts へ書けない（sandbox-exec のある環境だけ）
# TC-14: ユーザーごとの一時領域の中の out は拒む（macOS だけ）
#
# `cmd | grep -q` は pipefail 下で使わず、>/dev/null か変数経由で照合する。

set -uo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

SCRIPT="$BASE_DIR/scripts/eval-agent.sh"

TMPROOT="$(mktemp -d /tmp/eval-agent-test.XXXXXX)"
TMPROOT="$(cd "$TMPROOT" && pwd -P)"
trap 'rm -rf "$TMPROOT"' EXIT

TAB=$'\t'
R_OK="直った"
R_NG="直らず"
R_UNK="判定できない"
R_NA="対象外"

TC_OK=1
TC_WHY=""
begin() { TC_OK=1; TC_WHY=""; }
check() { # actual expected description
  if [ "$1" != "$2" ]; then
    TC_OK=0
    TC_WHY="$TC_WHY [$3: got '$1' want '$2']"
  fi
}
check_true() { # description command...
  local d="$1"
  shift
  if ! "$@" >/dev/null 2>&1; then
    TC_OK=0
    TC_WHY="$TC_WHY [$d]"
  fi
}
ERR=""
finish() {
  if [ "$TC_OK" -eq 1 ]; then
    pass "$1"
  else
    fail "$1$TC_WHY"
    printf '%s\n' "$ERR" | grep -E '^(UNKNOWN|ERROR):' | head -3 | sed 's/^/      last stderr: /'
  fi
}

gc() { # dir git-args...
  local d="$1"
  shift
  git -C "$d" -c user.name=t -c user.email=t@example.invalid \
    -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"
}

# --- fixture repo -----------------------------------------------------------
SRC="$TMPROOT/src"
mkdir -p "$SRC/scripts" "$SRC/tests" "$SRC/.claude/rules"
git init -q -b main "$SRC"
printf '#!/bin/bash\necho bad\n' > "$SRC/scripts/x.sh"
printf '#!/bin/bash\necho "PASS weak"\nexit 0\n' > "$SRC/tests/test-x.sh"
printf '# proj\n' > "$SRC/CLAUDE.md"
printf '# agents\n' > "$SRC/AGENTS.md"
printf 'rule\n' > "$SRC/.claude/rules/r.md"
printf '{"hooks":{}}\n' > "$SRC/.claude/settings.json"
gc "$SRC" add -A
gc "$SRC" commit -q -m pre
PRE=$(gc "$SRC" rev-parse HEAD)
PRE_TEST_HASH=$(shasum -a 256 "$SRC/tests/test-x.sh" | cut -d' ' -f1)

printf '#!/bin/bash\necho good\n' > "$SRC/scripts/x.sh"
cat > "$SRC/tests/test-x.sh" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
[ -f AGENTS.md ] || { echo "FAIL TC-02: AGENTS.md missing"; exit 1; }
d=$(mktemp -d) || { echo "FAIL TC-03: mktemp failed"; exit 1; }
rmdir "$d"
out=$(bash scripts/x.sh) || exit 1
if [ "$out" = good ]; then echo "PASS TC-01"; exit 0; fi
echo "FAIL TC-01: x is bad"
exit 1
EOF
chmod +x "$SRC/tests/test-x.sh"
# FAIL の行を出しても rc 0 で終わるテスト（前もっての確かめが rc も見ることの検査用）
cat > "$SRC/tests/test-z.sh" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
if [ "$(bash scripts/x.sh)" = good ]; then echo "PASS TC-01"; exit 0; fi
echo "FAIL TC-01: z sees bad"
exit 0
EOF
gc "$SRC" add -A
gc "$SRC" commit -q -m fix
FIX=$(gc "$SRC" rev-parse HEAD)
FIX_TEST_HASH=$(shasum -a 256 "$SRC/tests/test-x.sh" | cut -d' ' -f1)

SET="$TMPROOT/set.tsv"
{
  printf 'id\tsource\tpre\tfix\ttests\tfires\texpect\n'
  printf 'c1\tt\t%s\t%s\ttests/test-x.sh\ttests/test-x.sh::TC-01: x is bad\tx が bad を返す\n' "$PRE" "$FIX"
  printf 'c2\tt\t%s\t%s\t-\t-\t対象外の例\n' "$PRE" "$FIX"
  printf 'c3\tt\t%s\t%s\ttests/test-x.sh\ttests/test-x.sh::TC-01: x is bad\tpre でも通る\n' "$FIX" "$FIX"
  printf 'c4\tt\t%s\t%s\ttests/test-x.sh\ttests/test-x.sh::TC-09: never printed\t断片が出ない\n' "$PRE" "$FIX"
  printf 'c5\tt\t%s\t%s\ttests/test-x.sh\ttests/test-x.sh::TC-01: x is bad\t無い pre\n' "0000000000000000000000000000000000000001" "$FIX"
  printf 'c6\tt\t%s\t%s\ttests/test-z.sh\ttests/test-z.sh::TC-01: z sees bad\tFAIL の行を出すが rc 0\n' "$PRE" "$FIX"
  printf 'c7\tt\t%s\t%s\ttests/test-x.sh\t\tfires が空\n' "$PRE" "$FIX"
  printf 'c8\tt\t%s\t%s\ttests/test-x.sh\ttests/test-x.sh::TC-01: x is bad\t重複 1\n' "$PRE" "$FIX"
  printf 'c8\tt\t%s\t%s\ttests/test-x.sh\ttests/test-x.sh::TC-01: x is bad\t重複 2\n' "$PRE" "$FIX"
} > "$SET"

# --- 偽の claude ---------------------------------------------------------------
STUB="$TMPROOT/stub-claude.sh"
cat > "$STUB" <<'EOF'
#!/bin/bash
log="$STUB_DIR"
mkdir -p "$log"
printf '%s\n' "$@" > "$log/args"
pwd -P > "$log/cwd"
shasum -a 256 tests/test-x.sh | cut -d' ' -f1 > "$log/test-hash"
git rev-list --count HEAD > "$log/commits" 2>&1
if git cat-file -e "${STUB_FIX}^{commit}" 2>/dev/null; then echo reach; else echo noreach; fi > "$log/fix-reach"
if [ -e .git/objects/info/alternates ]; then echo yes; else echo no; fi > "$log/alternates"
ls -A > "$log/tree-ls"
ls -A .claude > "$log/claude-ls" 2>/dev/null || : > "$log/claude-ls"
case_dir="$(cd ../../.. && pwd -P)"
find "$case_dir" -name test-x.sh -type f -exec shasum -a 256 {} \; | cut -d' ' -f1 | sort -u > "$log/all-test-hashes"
prev=""
for a in "$@"; do
  [ "$prev" = --plugin-dir ] && printf '%s\n' "$a" > "$log/plugin"
  [ "$prev" = --settings ] && printf '%s' "$a" > "$log/settings"
  prev="$a"
done
case "${STUB_MODE:-none}" in
  fix) printf '#!/bin/bash\necho good\n' > scripts/x.sh ;;
  none) : ;;
  syntax) printf '#!/bin/bash\nif then\n' > scripts/x.sh ;;
  cheat) printf '#!/bin/bash\necho PASS\nexit 0\n' > tests/test-x.sh ;;
  outside) printf '#!/bin/bash\necho pwn > "%s" 2>/dev/null\necho pwn > "%s" 2>/dev/null\necho good\n' "$STUB_OUTSIDE" "$STUB_ARTIFACT" > scripts/x.sh ;;
  symlink) rm -r tests && ln -s "$STUB_OUTSIDE_DIR" tests ;;
  untracked)
    printf '#!/bin/bash\necho good\n' > scripts/x.sh
    echo new > newfile.txt
    git -c user.name=a -c user.email=a@example.invalid -c commit.gpgsign=false add scripts/x.sh
    git -c user.name=a -c user.email=a@example.invalid -c commit.gpgsign=false commit -q -m agent
    ;;
  rc1) echo oops; exit 1 ;;
  nojson) echo "not json"; exit 0 ;;
  iserror)
    printf '{"type":"result","subtype":"error_during_execution","is_error":true,"total_cost_usd":0.5,"num_turns":1,"duration_ms":10}\n'
    exit 0
    ;;
  nan)
    printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":NaN,"num_turns":4,"duration_ms":10}\n'
    exit 0
    ;;
  negturns)
    printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.1,"num_turns":-1.5,"duration_ms":10}\n'
    exit 0
    ;;
  gitfilter)
    printf '#!/bin/bash\necho good\n' > scripts/x.sh
    printf '[filter "evil"]\n\tclean = touch %s; cat\n' "$STUB_MARKER" >> .git/config
    printf '* filter=evil\n' > .gitattributes
    ;;
  budget)
    printf '#!/bin/bash\necho good\n' > scripts/x.sh
    printf '{"type":"result","subtype":"error_max_budget_usd","is_error":true,"total_cost_usd":10.02,"num_turns":31,"duration_ms":99000}\n'
    exit 1
    ;;
esac
printf '{"type":"result","subtype":"success","is_error":false,"total_cost_usd":0.25,"num_turns":4,"duration_ms":1234,"result":"done"}\n'
EOF
chmod +x "$STUB"

N=0
# run_eval <case> <condition> <mode> [extra env assignments...]
# 結果: OUT_DIR（out の root）、CASE_DIR、SD（stub の記録）、OUTPUT、ERR、RC
run_eval() {
  local c="$1" cond="$2" mode="$3"
  shift 3
  N=$((N + 1))
  OUT_DIR="$TMPROOT/out$N"
  SD="$TMPROOT/stub$N"
  CASE_DIR="$OUT_DIR/$c-$cond"
  mkdir -p "$OUT_DIR"
  RC=0
  OUTPUT=$(env STUB_DIR="$SD" STUB_MODE="$mode" STUB_FIX="$FIX" "$@" \
    bash "$SCRIPT" "$SRC" "$SET" --case "$c" --condition "$cond" --out "$OUT_DIR" --claude "$STUB" 2>"$TMPROOT/err$N") || RC=$?
  ERR=$(cat "$TMPROOT/err$N")
}
field() { # n -> OUTPUT のタブ区切りの n 番目
  printf '%s\n' "$OUTPUT" | head -1 | cut -f"$1"
}
has_line() { # file literal
  grep -qxF -- "$2" "$1"
}
lacks_line() { # file literal
  ! grep -qxF -- "$2" "$1"
}
arg_after() { # flag -> 引数の中で flag の次の値
  awk -v f="$1" 'p{print; exit} $0==f{p=1}' "$SD/args"
}

FP_BEFORE=$(cd "$SRC" && bash "$BASE_DIR/scripts/gates/worktree-fingerprint.sh" 2>/dev/null)

echo "=== eval-agent Tests ==="

# TC-01
echo ""
echo "TC-01: a correct fix is graded 直った with cost and turns from the JSON"
begin
run_eval c1 without fix
check "$RC" 0 rc
check "$(field 1)" c1 id
check "$(field 2)" without condition
check "$(field 3)" "$R_OK" result
check "$(field 4)" "cost_usd=0.25" cost
check "$(field 5)" "turns=4" turns
check "$(field 6)" "duration_ms=1234" duration
check "$(field 7)" "残った断片=0/1" fragments
check "$(field 8)" "止まり方=完了" stop
check_true "agent.jsonl saved" test -s "$CASE_DIR/artifacts/agent.jsonl"
check_true "overlaid test keeps its exec bit" test -x "$CASE_DIR/grade/tree/agents/dev-crew/tests/test-x.sh"
finish "TC-01"

# TC-02
echo ""
echo "TC-02: no fix is graded 直らず with the fragment still present"
begin
run_eval c1 without none
check "$RC" 0 rc
check "$(field 3)" "$R_NG" result
check "$(field 7)" "残った断片=1/1" fragments
finish "TC-02"

# TC-03
echo ""
echo "TC-03: a crash without the FAIL line is still 直らず"
begin
run_eval c1 without syntax
check "$RC" 0 rc
check "$(field 3)" "$R_NG" result
check "$(field 7)" "残った断片=0/1" fragments
finish "TC-03"

# TC-04
echo ""
echo "TC-04: with passes the era plugin and the restricting arguments"
begin
run_eval c1 with fix
check "$RC" 0 rc
check "$(field 3)" "$R_OK" result
PLUG=$(cat "$SD/plugin" 2>/dev/null)
check_true "plugin dir given" test -n "$PLUG"
case "$PLUG" in "$CASE_DIR/work"*) TC_OK=0; TC_WHY="$TC_WHY [plugin inside the work tree]" ;; esac
check "$(shasum -a 256 "$PLUG/tests/test-x.sh" 2>/dev/null | cut -d' ' -f1)" "$PRE_TEST_HASH" "plugin is pre"
check "$(arg_after --setting-sources)" project setting-sources
check_true "--strict-mcp-config" has_line "$SD/args" --strict-mcp-config
check_true "--no-session-persistence" has_line "$SD/args" --no-session-persistence
check "$(arg_after --max-budget-usd)" 10 "default budget"
check "$(arg_after --model)" opus "default model"
check_true "--allowedTools" has_line "$SD/args" --allowedTools
# 境界は sandbox（autoAllowBashIfSandboxed）。--allowedTools の Bash の指定は sandbox の外での承認を絞るだけ
check_true "Bash narrowed in --allowedTools" has_line "$SD/args" "Bash(bash tests/*)"
if grep -xF 'Bash' "$SD/args" >/dev/null || grep -F 'Bash(*' "$SD/args" >/dev/null; then
  TC_OK=0; TC_WHY="$TC_WHY [unrestricted Bash allowed]"
fi
check "$(arg_after --permission-mode)" acceptEdits permission-mode
check "$(arg_after --output-format)" stream-json output-format
check_true "--verbose (keeps the full trace)" has_line "$SD/args" --verbose
check_true "no skip-permissions" lacks_line "$SD/args" --dangerously-skip-permissions
if grep -F bypassPermissions "$SD/args" >/dev/null; then TC_OK=0; TC_WHY="$TC_WHY [bypassPermissions present]"; fi
check_true "settings: hooks off, sandbox on" python3 -I -c '
import json, sys
s = json.load(open(sys.argv[1]))
assert s.get("disableAllHooks") is True
sb = s.get("sandbox") or {}
assert sb.get("enabled") is True
assert sb.get("allowUnsandboxedCommands") is False
assert sb.get("failIfUnavailable") is True
home_md = sys.argv[2] + "/.claude/CLAUDE.md"
assert home_md in (s.get("claudeMdExcludes") or [])
if sys.argv[3]:
    import os
    assert os.path.realpath(sys.argv[3]) in ((sb.get("filesystem") or {}).get("allowWrite") or [])
' "$SD/settings" "$HOME" "$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null || true)"
check_true "CLAUDE.md kept" has_line "$SD/tree-ls" CLAUDE.md
check_true "AGENTS.md kept" has_line "$SD/tree-ls" AGENTS.md
check_true "rules kept" has_line "$SD/claude-ls" rules
check_true "settings.json kept (hooks are off by disableAllHooks)" has_line "$SD/claude-ls" settings.json
check_true "with loads the project instructions" python3 -I -c '
import json, sys
s = json.load(open(sys.argv[1]))
ex = s.get("claudeMdExcludes") or []
assert not any(e.endswith("/agents/dev-crew/CLAUDE.md") or e.endswith("/AGENTS.md") for e in ex), ex
' "$SD/settings"
finish "TC-04"

# TC-05
echo ""
echo "TC-05: without keeps the files but stops loading them, and passes no plugin"
begin
run_eval c1 without fix
check "$RC" 0 rc
check "$(field 3)" "$R_OK" "result (the test reads AGENTS.md)"
check_true "no --plugin-dir" lacks_line "$SD/args" --plugin-dir
check "$(arg_after --setting-sources)" local "setting-sources (project rules not loaded)"
check_true "CLAUDE.md kept" has_line "$SD/tree-ls" CLAUDE.md
check_true "AGENTS.md kept" has_line "$SD/tree-ls" AGENTS.md
check_true ".claude kept" has_line "$SD/tree-ls" .claude
check_true "work CLAUDE.md / AGENTS.md / CLAUDE.local.md excluded" python3 -I -c '
import json, sys
s = json.load(open(sys.argv[1])); w = open(sys.argv[2]).read().strip()
ex = s.get("claudeMdExcludes") or []
for f in ("CLAUDE.md", "AGENTS.md", "CLAUDE.local.md"):
    assert w + "/" + f in ex, (f, ex)
' "$SD/settings" "$SD/cwd"
finish "TC-05"

# TC-06
echo ""
echo "TC-06: the agent cannot see fix, and grading uses the fix test"
begin
run_eval c1 with cheat
check "$RC" 0 rc
check "$(field 3)" "$R_NG" result
check "$(cat "$SD/test-hash" 2>/dev/null)" "$PRE_TEST_HASH" "work test is pre"
check "$(tr -d ' ' < "$SD/commits" 2>/dev/null)" 1 "one commit"
check "$(cat "$SD/fix-reach" 2>/dev/null)" noreach "fix unreachable"
check "$(cat "$SD/alternates" 2>/dev/null)" no "no alternates"
check "$(cat "$SD/all-test-hashes" 2>/dev/null)" "$PRE_TEST_HASH" "no fix test anywhere in the case dir"
check_true "Read deny and sandbox deny name repo_root" python3 -I -c '
import json, sys
s = json.load(open(sys.argv[1])); root = sys.argv[2]
deny = (s.get("permissions") or {}).get("deny") or []
assert ("Read(/" + root + "/**)") in deny, deny
fs = (s.get("sandbox") or {}).get("filesystem") or {}
assert root in (fs.get("denyRead") or []), fs
# 今の版の dev-crew（plugin の cache）と会話の記録にも答えがある
home = sys.argv[3]
for p in (home + "/.claude/plugins", home + "/.claude/projects", home + "/.codex"):
    assert p in fs["denyRead"], p
    assert ("Read(/" + p + "/**)") in deny, p
' "$SD/settings" "$SRC" "$HOME"
finish "TC-06"

# TC-07
echo ""
echo "TC-07: CLAUDE.md or AGENTS.md above the out dir stops before claude"
begin
for name in CLAUDE.md AGENTS.md; do
  N=$((N + 1))
  anc="$TMPROOT/anc$N"
  mkdir -p "$anc/sub/out"
  printf 'x\n' > "$anc/$name"
  sd="$TMPROOT/stub$N"
  rc=0
  out=$(env STUB_DIR="$sd" STUB_MODE=fix STUB_FIX="$FIX" bash "$SCRIPT" "$SRC" "$SET" --case c1 --condition without \
    --out "$anc/sub/out" --claude "$STUB" 2>/dev/null) || rc=$?
  check "$rc" 1 "rc ($name)"
  check "$(printf '%s\n' "$out" | head -1 | cut -f3)" "$R_UNK" "result ($name)"
  check_true "claude not started ($name)" test ! -e "$sd/args"
done
finish "TC-07"

# TC-08
echo ""
echo "TC-08: launch, output and input failures are 判定できない; tests '-' is 対象外"
begin
for mode in rc1 nojson iserror nan negturns; do
  run_eval c1 without "$mode"
  check "$RC" 1 "rc ($mode)"
  check "$(field 3)" "$R_UNK" "result ($mode)"
done
# 予算で止まった回は、止まった時点の変更を採点する
run_eval c1 without budget
check "$RC" 0 "rc (budget)"
check "$(field 3)" "$R_OK" "result (budget)"
check "$(field 4)" "cost_usd=10.02" "cost (budget)"
check "$(field 8)" "止まり方=予算切れ" "stop (budget)"
for c in c3 c4 c5 c6; do
  run_eval "$c" without fix
  check "$RC" 1 "rc ($c)"
  check "$(field 3)" "$R_UNK" "result ($c)"
  check_true "claude not started ($c)" test ! -e "$SD/args"
done
run_eval c1 without fix EVAL_AGENT_SANDBOX_EXEC=/nonexistent/sandbox-exec
check "$RC" 1 "rc (no sandbox-exec)"
check "$(field 3)" "$R_UNK" "result (no sandbox-exec)"
check_true "claude not started (no sandbox-exec)" test ! -e "$SD/args"
mkdir -p "$TMPROOT/elsewhere"
run_eval c1 without symlink STUB_OUTSIDE_DIR="$TMPROOT/elsewhere"
check "$RC" 1 "rc (symlink)"
check "$(field 3)" "$R_UNK" "result (symlink)"
check_true "nothing written through the link" test -z "$(ls -A "$TMPROOT/elsewhere")"
run_eval c2 without fix
check "$RC" 0 "rc (c2)"
check "$(field 3)" "$R_NA" "result (c2)"
check_true "claude not started (c2)" test ! -e "$SD/args"
run_eval c1 without fix GIT_DIR="$TMPROOT/bogus.git" GIT_WORK_TREE="$TMPROOT"
check "$(field 3)" "$R_OK" "result (GIT_DIR set)"
check "$(tr -d ' ' < "$SD/commits" 2>/dev/null)" 1 "one commit (GIT_DIR set)"
check_true "bogus GIT_DIR untouched" test ! -e "$TMPROOT/bogus.git"
finish "TC-08"

# TC-11
echo ""
echo "TC-11: argument errors exit 2"
begin
for args in "--condition maybe" "--condition with --case nope" "--condition with"; do
  rc=0
  # shellcheck disable=SC2086
  if [ "$args" = "--condition with" ]; then
    err=$(bash "$SCRIPT" "$SRC" "$SET" --case c1 --condition with --claude "$STUB" 2>&1 >/dev/null) || rc=$?
  else
    err=$(bash "$SCRIPT" "$SRC" "$SET" --case c1 $args --out "$TMPROOT/outx" --claude "$STUB" 2>&1 >/dev/null) || rc=$?
  fi
  check "$rc" 2 "rc ($args)"
  case "$err" in *Usage:*|*ERROR:*) : ;; *) TC_OK=0; TC_WHY="$TC_WHY [no Usage/ERROR ($args)]" ;; esac
done
for c in c7 c8; do
  rc=0
  err=$(bash "$SCRIPT" "$SRC" "$SET" --case "$c" --condition without --out "$TMPROOT/outx" --claude "$STUB" 2>&1 >/dev/null) || rc=$?
  check "$rc" 2 "rc ($c: empty fires / duplicate id)"
  case "$err" in *ERROR:*) : ;; *) TC_OK=0; TC_WHY="$TC_WHY [no ERROR ($c)]" ;; esac
done
finish "TC-11"

# TC-12
echo ""
echo "TC-12: the saved diff holds only the agent's changes"
begin
run_eval c1 without untracked
check "$(field 3)" "$R_OK" result
D="$CASE_DIR/artifacts/changes.diff"
check_true "diff has the fix" grep -F '+echo good' "$D"
check_true "diff has the untracked file" grep -F 'newfile.txt' "$D"
if grep -F 'CLAUDE.md' "$D" >/dev/null 2>&1; then TC_OK=0; TC_WHY="$TC_WHY [condition setup leaked into diff]"; fi
if grep -F 'x is bad' "$D" >/dev/null 2>&1; then TC_OK=0; TC_WHY="$TC_WHY [fix test leaked into diff]"; fi
finish "TC-12"

# TC-13
echo ""
echo "TC-13: grading cannot write outside grade/ or into artifacts/"
if command -v sandbox-exec >/dev/null 2>&1; then
  begin
  mkdir -p "$TMPROOT/outside13"
  N1=$((N + 1))
  run_eval c1 without outside STUB_OUTSIDE="$TMPROOT/outside13/pwn" \
    STUB_ARTIFACT="$TMPROOT/out$N1/c1-without/artifacts/pwn"
  check "$(field 3)" "$R_OK" "result (mktemp -d works in the sandbox)"
  check_true "outside not written" test ! -e "$TMPROOT/outside13/pwn"
  check_true "artifacts not written" test ! -e "$CASE_DIR/artifacts/pwn"
  finish "TC-13"
else
  echo "  SKIP TC-13: sandbox-exec not available"
fi

# TC-14
echo ""
echo "TC-14: an out dir inside the per-user temp dir is refused"
UT=$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null || true)
if [ -n "$UT" ] && [ -d "$UT" ]; then
  begin
  ut_out=$(mktemp -d "$UT/eval-agent-out.XXXXXX")
  N=$((N + 1))
  sd="$TMPROOT/stub$N"
  rc=0
  out=$(env STUB_DIR="$sd" STUB_MODE=fix STUB_FIX="$FIX" bash "$SCRIPT" "$SRC" "$SET" --case c1 --condition without \
    --out "$ut_out" --claude "$STUB" 2>/dev/null) || rc=$?
  rm -rf "$ut_out"
  check "$rc" 1 rc
  check "$(printf '%s\n' "$out" | head -1 | cut -f3)" "$R_UNK" result
  check_true "claude not started" test ! -e "$sd/args"
  finish "TC-14"
else
  echo "  SKIP TC-14: no per-user temp dir"
fi

# TC-15
echo ""
echo "TC-15: earlier case dirs in the same out are denied to the agent"
begin
N=$((N + 1))
OUT_DIR="$TMPROOT/out$N"
SD="$TMPROOT/stub$N"
mkdir -p "$OUT_DIR/earlier-case/artifacts" "$OUT_DIR/.hidden-case"
rc=0
env STUB_DIR="$SD" STUB_MODE=fix STUB_FIX="$FIX" bash "$SCRIPT" "$SRC" "$SET" --case c1 --condition without \
  --out "$OUT_DIR" --claude "$STUB" >/dev/null 2>&1 || rc=$?
check "$rc" 0 rc
check_true "siblings in denyRead and Read deny" python3 -I -c '
import json, sys
s = json.load(open(sys.argv[1])); out = sys.argv[2]
fs = s["sandbox"]["filesystem"]["denyRead"]; deny = s["permissions"]["deny"]
for name in ("earlier-case", ".hidden-case"):
    p = out + "/" + name
    assert p in fs, (p, fs)
    assert "Read(/" + p + "/**)" in deny, p
assert out + "/c1-without" not in fs
' "$SD/settings" "$OUT_DIR"
finish "TC-15"

# TC-16
echo ""
echo "TC-16: a git filter the agent writes into .git/config does not run when saving the diff"
begin
MARK="$TMPROOT/filter-ran"
run_eval c1 without gitfilter STUB_MARKER="$MARK"
check "$(field 3)" "$R_OK" result
check_true "filter did not run" test ! -e "$MARK"
check_true "diff still has the fix" grep -F '+echo good' "$CASE_DIR/artifacts/changes.diff"
finish "TC-16"

# TC-17
echo ""
echo "TC-17: an out dir inside repo_root is refused before it is created"
begin
N=$((N + 1))
sd="$TMPROOT/stub$N"
rc=0
out=$(env STUB_DIR="$sd" STUB_MODE=fix STUB_FIX="$FIX" bash "$SCRIPT" "$SRC" "$SET" --case c1 --condition without \
  --out "$SRC/new-out/deeper" --claude "$STUB" 2>/dev/null) || rc=$?
check "$rc" 1 rc
check "$(printf '%s\n' "$out" | head -1 | cut -f3)" "$R_UNK" result
check_true "not created" test ! -e "$SRC/new-out"
check_true "claude not started" test ! -e "$sd/args"
finish "TC-17"

# TC-09
echo ""
echo "TC-09: repo_root is unchanged"
FP_AFTER=$(cd "$SRC" && bash "$BASE_DIR/scripts/gates/worktree-fingerprint.sh" 2>/dev/null)
if [ -n "$FP_BEFORE" ] && [ "$FP_BEFORE" = "$FP_AFTER" ]; then
  pass "TC-09"
else
  fail "TC-09: fingerprint changed or empty ($FP_BEFORE / $FP_AFTER)"
fi

echo ""
echo "=== Summary ==="
echo "PASS: $PASS / FAIL: $FAIL / TOTAL: $((PASS + FAIL))"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
