#!/bin/bash
# test-fail-before-fix.sh - 直す前に落ちるテストを確かめる scripts/gates/fail-before-fix.sh と、
# それを呼ぶ pre-commit-gate.sh の検査 5 の契約
#
# 実物の履歴には依存しない。各 TC は mktemp -d の下に <case>/root/agents/proj の repo を作る
# （run-tests.sh のスナップショットと同じく、repo の 2 つ上に docs/ を置けるようにする）。
# main の版: scripts/x.sh は bad を出す。tests/test-old.sh はいつも通る。
# 直した作業ツリー: scripts/x.sh は good を出し、tests/test-x.sh が good を確かめる。
#
# TC-01: 直す前に落ち、今の版で通る → RESULT: PASS。gate（key あり）も PASS
# TC-02: 直す前にも通るテストだけ → PASSES_BEFORE、gate は BLOCK
# TC-03: 今の版で落ちる（対象外の entry もある） → FAILS_NOW、gate は BLOCK
# TC-04: tests/ を変えない → NO_TESTS、gate は BLOCK して entry の書き方を出す
# TC-05: TC-04 に対象外の entry → gate は PASS で理由と RESULT を出す
# TC-06: 対象外 / OVERRIDE の行の負例（2 ロケール）は検査 4 と検査 5 の両方で BLOCK
# TC-07: 直す前に FAIL の行を出さずに落ちるテストだけ → PASSES_BEFORE
# TC-08: 未追跡の新しいテストも対象
# TC-09: branch に直しの commit があっても、基点は main との merge-base
# TC-10: tests/ の fixture は重ね、流すのは tests/test-*.sh だけ
# TC-11: リンク・基点が無い → UNKNOWN。どの TC でも元の repo は変わらない
# TC-12: dev-crew.json の key はトップレベルの真偽値 true のときだけ有効
# TC-14: 今の版の失敗は対象外でも、直す前の版が作れなくても BLOCK。子の出力の組を確かめる
# TC-15: rename、空白と非 ASCII を名前に含むテスト
# TC-16: repo の 2 つ上の docs/test_architecture.md を両側で読める
# TC-17: commit skill が pre-commit-gate.sh を Base directory からの相対で呼ぶ
# TC-18: index と作業ツリーの食い違い・.git がファイル → UNKNOWN。GIT_DIR を渡しても元の git に触れない
# TC-13（eval-replay の lib への移し替え）は tests/test-eval-replay.sh が full suite の中で確かめる
#
# `cmd | grep -q` は pipefail 下で使わず、変数に受けてから照合する。

set -uo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

SCRIPT="$BASE_DIR/scripts/gates/fail-before-fix.sh"
GATE="$BASE_DIR/scripts/gates/pre-commit-gate.sh"

TMPROOT="$(mktemp -d "${TMPDIR:-/tmp}/fail-before-fix-test.XXXXXX")"
trap 'rm -rf "$TMPROOT"' EXIT

TC_OK=1
TC_WHY=""
begin() { TC_OK=1; TC_WHY=""; }
check() { # actual expected description
  if [ "$1" != "$2" ]; then
    TC_OK=0
    TC_WHY="$TC_WHY [$3: got '$1' want '$2']"
  fi
}
has() { # haystack needle description
  case "$1" in
    *"$2"*) ;;
    *) TC_OK=0; TC_WHY="$TC_WHY [$3: missing '$2']" ;;
  esac
}
lacks() { # haystack needle description
  case "$1" in
    *"$2"*) TC_OK=0; TC_WHY="$TC_WHY [$3: unexpected '$2']" ;;
  esac
}
finish() { if [ "$TC_OK" -eq 1 ]; then pass "$1"; else fail "$1$TC_WHY"; fi; }

gc() { # dir git-args...
  local d="$1"
  shift
  git -C "$d" -c user.name=t -c user.email=t@example.invalid \
    -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"
}

# --- 一時 repo ---------------------------------------------------------------
CASE=""
REPO=""
new_case() { # name
  CASE="$TMPROOT/$1"
  REPO="$CASE/root/agents/proj"
  mkdir -p "$REPO/scripts" "$REPO/tests"
  git init -q -b main "$REPO"
  printf '#!/bin/bash\necho bad\n' > "$REPO/scripts/x.sh"
  printf '#!/bin/bash\n# always passes\necho "PASS: TC-O1"\n' > "$REPO/tests/test-old.sh"
  gc "$REPO" add -A >/dev/null 2>&1
  gc "$REPO" commit -q -m base >/dev/null 2>&1
}

fix_x() { printf '#!/bin/bash\necho good\n' > "$REPO/scripts/x.sh"; }

# x.sh が good を出すか確かめるテスト。作業ディレクトリ（repo の根）に痕跡を書く
write_test_x() { # path（repo からの相対）
  cat > "$REPO/$1" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
date > touched-by-test.txt
out="$(bash scripts/x.sh)"
if [ "$out" = good ]; then echo "PASS: TC-X1"; exit 0; fi
printf '\033[31mFAIL\033[0m TC-X1 got %s\n' "$out"
exit 1
EOF
}

# 元の repo の状態の指紋（作業ツリーのファイルの hash、index、refs）
fp() {
  (
    cd "$REPO" || exit 1
    git status --porcelain=v1 --untracked-files=all
    git for-each-ref
    find . -path ./.git -prune -o -type f -print | LC_ALL=C sort | while IFS= read -r f; do
      printf '%s %s\n' "$(shasum "$f" | cut -d' ' -f1)" "$f"
    done
  )
}

# fail-before-fix.sh を流し F_OUT / F_RC / F_RES（1 行目）に入れる
run_f() { # extra args...
  F_OUT=$(bash "$SCRIPT" "$REPO" "$@" 2>&1) && F_RC=0 || F_RC=$?
  F_RES=$(printf '%s\n' "$F_OUT" | head -n 1)
}

# 指紋を取って流し、元の repo が変わらないことも確かめる
run_f_fp() {
  local before after
  before="$(fp)"
  run_f "$@"
  after="$(fp)"
  check "$after" "$before" "original repo unchanged"
}

# --- pre-commit-gate の fixture ----------------------------------------------
enable_key() { # [JSON の本文]
  local j="${1:-}"
  [ -n "$j" ] || j='{"fail_before_fix": true}'
  mkdir -p "$REPO/.claude"
  printf '%s\n' "$j" > "$REPO/.claude/dev-crew.json"
}

DOC=""
# mk_cycle <Progress Log の後ろに足す本文> [PRE-RED GATE の本文] [Progress Log の前の本文]
mk_cycle() {
  local extra="$1" prg="${2-- pre-red-gate: PASS}" pre="${3-}"
  mkdir -p "$REPO/docs/cycles"
  DOC="$REPO/docs/cycles/20261213_0000_fixture.md"
  {
    printf -- '---\nphase: COMMIT\nretro_status: captured\n---\n# fixture\n\n'
    printf '%s' "$pre"
    printf -- '## Progress Log\n\n### 2026-12-13 09:00 - PRE-RED GATE\n%s\n\n' "$prg"
    printf -- '### 2026-12-13 09:20 - REVIEW\n- Codex review: 直す 0 / 人間に戻す 0 / 記録のみ 0\n- Phase completed\n\n'
    printf '%s' "$extra"
  } > "$DOC"
}

run_g() { # [gate script]
  local g="${1:-$GATE}"
  G_OUT=$(bash "$g" "$DOC" 2>&1) && G_RC=0 || G_RC=$?
}

EXEMPT_OK=$'### 2026-12-13 09:30 - FAIL-BEFORE-FIX\n- fail-before-fix: 対象外（文書だけの変更）\n'

echo "=== fail-before-fix ==="

echo "TC-01: fails before the fix and passes now"
begin
new_case tc01
fix_x
write_test_x tests/test-x.sh
gc "$REPO" add tests/test-x.sh >/dev/null 2>&1
run_f_fp
check "$F_RC" 0 "rc"
check "$F_RES" "RESULT: PASS" "result"
has "$F_OUT" "FAIL TC-X1 got bad" "before-side FAIL line is shown"
enable_key
mk_cycle ""
run_g
check "$G_RC" 0 "gate rc"
has "$G_OUT" "RESULT: PASS" "gate shows result"
finish "TC-01"

echo "TC-02: changed tests that also pass before the fix"
begin
new_case tc02
printf '#!/bin/bash\n# reworded comment\necho "PASS: TC-O1"\n' > "$REPO/tests/test-old.sh"
run_f_fp
check "$F_RC" 1 "rc"
check "$F_RES" "RESULT: PASSES_BEFORE" "result"
enable_key
mk_cycle ""
run_g
check "$G_RC" 1 "gate rc"
has "$G_OUT" "PASSES_BEFORE" "gate names the result"
finish "TC-02"

echo "TC-03: a test fails now, even with an exemption entry"
begin
new_case tc03
fix_x
write_test_x tests/test-x.sh
printf '#!/bin/bash\necho "FAIL: TC-Z1 always"\nexit 1\n' > "$REPO/tests/test-z.sh"
run_f_fp
check "$F_RC" 1 "rc"
check "$F_RES" "RESULT: FAILS_NOW" "result"
enable_key
mk_cycle "$EXEMPT_OK"
run_g
check "$G_RC" 1 "gate rc"
has "$G_OUT" "FAILS_NOW" "gate names the result"
lacks "$G_OUT" "PASS: All pre-COMMIT gate checks passed." "gate must not pass"
finish "TC-03"

echo "TC-04: no changed tests and no exemption"
begin
new_case tc04
fix_x
run_f_fp
check "$F_RC" 1 "rc"
check "$F_RES" "RESULT: NO_TESTS" "result"
enable_key
mk_cycle ""
run_g
check "$G_RC" 1 "gate rc"
has "$G_OUT" "NO_TESTS" "gate names the result"
has "$G_OUT" "- FAIL-BEFORE-FIX" "gate shows the entry heading"
has "$G_OUT" "- fail-before-fix: 対象外（" "gate shows the entry line"
finish "TC-04"

echo "TC-05: no changed tests with a reasoned exemption"
begin
new_case tc05
fix_x
enable_key
mk_cycle "$EXEMPT_OK"
run_g
check "$G_RC" 0 "gate rc"
has "$G_OUT" "文書だけの変更" "gate shows the reason"
has "$G_OUT" "NO_TESTS" "gate shows the computed result"
finish "TC-05"

echo "TC-06: malformed exemption / override lines BLOCK in both checks and both locales"
new_case tc06
fix_x
enable_key
NBSP=$'\xc2\xa0'
FWSP='　'
H5='### 2026-12-13 09:30 - FAIL-BEFORE-FIX'
H4='### 2026-12-13 09:00 - PRE-RED GATE'
# 変種ごとに: 名前、FAIL-BEFORE-FIX の本文（検査 5 用）、PRE-RED GATE の本文（検査 4 用）
# 検査 4 用は、Progress Log の PRE-RED GATE entry の本文をこの形にし、検査 5 は正しい対象外を置く
v_names=()
v5=()
v4=()
add_v() { v_names+=("$1"); v5+=("$2"); v4+=("$3"); }
add_v empty "$H5"$'\n- fail-before-fix: 対象外（）\n' "- pre-red-gate: OVERRIDE（）"
add_v empty-note "$H5"$'\n- fail-before-fix: 対象外（）補足（x）\n' "- pre-red-gate: OVERRIDE（）補足（x）"
add_v fullwidth "$H5"$'\n- fail-before-fix: 対象外（'"${FWSP}"$'）\n' "- pre-red-gate: OVERRIDE（${FWSP}）"
add_v nbsp "$H5"$'\n- fail-before-fix: 対象外（'"${NBSP}"$'）\n' "- pre-red-gate: OVERRIDE（${NBSP}）"
add_v fence-bt "$H5"$'\n- fail-before-fix: BLOCK（x）\n```\n- fail-before-fix: 対象外（x）\n```\n' $'- pre-red-gate: BLOCK（x）\n```\n- pre-red-gate: PASS\n```'
add_v fence-tilde "$H5"$'\n- fail-before-fix: BLOCK（x）\n~~~\n- fail-before-fix: 対象外（x）\n~~~\n' $'- pre-red-gate: BLOCK（x）\n~~~\n- pre-red-gate: PASS\n~~~'
add_v fence-indent3 "$H5"$'\n- fail-before-fix: BLOCK（x）\n   ```\n- fail-before-fix: 対象外（x）\n   ```\n' $'- pre-red-gate: BLOCK（x）\n   ```\n- pre-red-gate: PASS\n   ```'
add_v fence-nested "$H5"$'\n- fail-before-fix: BLOCK（x）\n````\n```\n- fail-before-fix: 対象外（x）\n```\n````\n' $'- pre-red-gate: BLOCK（x）\n````\n```\n- pre-red-gate: PASS\n```\n````'
add_v not-last "$H5"$'\n- fail-before-fix: 対象外（x）\n\n'"$H5"$'\n- fail-before-fix: BLOCK（x）\n' $'- pre-red-gate: PASS\n\n### 2026-12-13 09:05 - PRE-RED GATE\n- pre-red-gate: BLOCK（x）'
for loc in C ja_JP.UTF-8; do
  i=0
  while [ "$i" -lt "${#v_names[@]}" ]; do
    name="${v_names[$i]}"
    begin
    # 検査 5: PRE-RED GATE は正しく、FAIL-BEFORE-FIX が変種
    mk_cycle "${v5[$i]}"
    G_OUT=$(LC_ALL="$loc" bash "$GATE" "$DOC" 2>&1) && G_RC=0 || G_RC=$?
    check "$G_RC" 1 "check 5 rc"
    has "$G_OUT" "fail-before-fix" "check 5 is the one that blocks"
    # 検査 4: PRE-RED GATE が変種、FAIL-BEFORE-FIX は正しい
    mk_cycle "$EXEMPT_OK" "${v4[$i]}"
    G_OUT=$(LC_ALL="$loc" bash "$GATE" "$DOC" 2>&1) && G_RC=0 || G_RC=$?
    check "$G_RC" 1 "check 4 rc"
    has "$G_OUT" "pre-red-gate result not recorded" "check 4 is the one that blocks"
    finish "TC-06 $name ($loc)"
    i=$((i + 1))
  done
done
# 範囲の外: Progress Log より前の節にだけある
begin
mk_cycle "" "- pre-red-gate: PASS" "## Implementation Notes"$'\n\n'"$H5"$'\n- fail-before-fix: 対象外（x）\n\n'
run_g
check "$G_RC" 1 "outside Progress Log rc"
finish "TC-06 outside-progress-log"
# 正例: 理由の後ろに注記があっても通る
begin
mk_cycle "$H5"$'\n- fail-before-fix: 対象外（文書だけ）補足\n'
run_g
check "$G_RC" 0 "positive with note rc"
finish "TC-06 positive-with-note"

echo "TC-07: fails before the fix without a FAIL line"
begin
new_case tc07
printf 'echo good\n' > "$REPO/scripts/lib.sh"
cat > "$REPO/tests/test-lib.sh" <<'EOF'
#!/bin/bash
set -e
cd "$(dirname "$0")/.."
source scripts/lib.sh >/dev/null
echo "PASS: TC-L1"
EOF
run_f_fp
check "$F_RC" 1 "rc"
check "$F_RES" "RESULT: PASSES_BEFORE" "result"
finish "TC-07"

echo "TC-08: an untracked new test is included"
begin
new_case tc08
fix_x
write_test_x tests/test-x.sh
run_f_fp
check "$F_RC" 0 "rc"
check "$F_RES" "RESULT: PASS" "result"
has "$F_OUT" "tests/test-x.sh" "the untracked test is listed"
finish "TC-08"

echo "TC-09: the base is the merge-base with main"
begin
new_case tc09
gc "$REPO" checkout -q -b feat >/dev/null 2>&1
fix_x
gc "$REPO" add -A >/dev/null 2>&1
gc "$REPO" commit -q -m "fix on branch" >/dev/null 2>&1
write_test_x tests/test-x.sh
run_f_fp
check "$F_RC" 0 "rc"
check "$F_RES" "RESULT: PASS" "result"
finish "TC-09"

echo "TC-10: fixtures under tests/ are overlaid, only tests/test-*.sh run"
begin
new_case tc10
fix_x
mkdir -p "$REPO/tests/data"
printf 'good\n' > "$REPO/tests/data/expected.txt"
printf '#!/bin/bash\necho "FAIL: helper must not run"\nexit 1\n' > "$REPO/tests/helper.sh"
printf '#!/bin/bash\necho "FAIL: nested must not run"\nexit 1\n' > "$REPO/tests/data/test-nested.sh"
cat > "$REPO/tests/test-x.sh" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
[ -f tests/data/expected.txt ] || { echo "FAIL: TC-X1 fixture missing"; exit 1; }
want="$(cat tests/data/expected.txt)"
out="$(bash scripts/x.sh)"
if [ "$out" = "$want" ]; then echo "PASS: TC-X1"; exit 0; fi
echo "FAIL: TC-X1 got $out"
exit 1
EOF
run_f_fp
check "$F_RC" 0 "rc"
check "$F_RES" "RESULT: PASS" "result"
has "$F_OUT" "TC-X1 got bad" "fails for the behaviour, not the fixture"
lacks "$F_OUT" "fixture missing" "fixture is overlaid"
lacks "$F_OUT" "must not run" "only tests/test-*.sh run"
finish "TC-10"

echo "TC-11: links and a missing base are UNKNOWN"
begin
new_case tc11a
ln -s /tmp "$REPO/tests/linkdir"
gc "$REPO" add -A >/dev/null 2>&1
gc "$REPO" commit -q -m "link in base" >/dev/null 2>&1
gc "$REPO" rm -q --cached tests/linkdir >/dev/null 2>&1
rm "$REPO/tests/linkdir"
mkdir -p "$REPO/tests/linkdir"
printf 'x\n' > "$REPO/tests/linkdir/f.txt"
fix_x
write_test_x tests/test-x.sh
run_f_fp
check "$F_RES" "RESULT: UNKNOWN" "destination parent is a link in the base"
check "$F_RC" 1 "rc"
new_case tc11b
fix_x
printf '#!/bin/bash\necho "PASS: TC-S1"\n' > "$CASE/outside.sh"
ln -s "$CASE/outside.sh" "$REPO/tests/test-s.sh"
run_f_fp
check "$F_RES" "RESULT: UNKNOWN" "source test is a link"
new_case tc11c
fix_x
write_test_x tests/test-x.sh
gc "$REPO" branch -q -m main trunk >/dev/null 2>&1
run_f_fp
check "$F_RES" "RESULT: UNKNOWN" "no main branch"
run_f_fp --base no-such-ref
check "$F_RES" "RESULT: UNKNOWN" "unknown --base"
finish "TC-11"

echo "TC-12: the key is a top-level JSON boolean true"
new_case tc12
fix_x
for variant in absent nokey false string nested; do
  begin
  case "$variant" in
    absent) rm -f "$REPO/.claude/dev-crew.json" ;;
    nokey) enable_key '{"review_policy": {"reviewer_model": "self"}}' ;;
    false) enable_key '{"fail_before_fix": false}' ;;
    string) enable_key '{"fail_before_fix": "true"}' ;;
    nested) enable_key '{"review_policy": {"fail_before_fix": true}}' ;;
  esac
  mk_cycle ""
  run_g
  check "$G_RC" 0 "rc"
  has "$G_OUT" "SKIP: fail-before-fix not enabled" "skip line"
  finish "TC-12 $variant"
done
begin
enable_key $'{\n  "fail_before_fix":\n    true\n}'
mk_cycle ""
run_g
check "$G_RC" 1 "split-line true enables the check"
has "$G_OUT" "NO_TESTS" "enabled check runs"
finish "TC-12 split-line"
begin
enable_key '{"fail_before_fix": true,'
mk_cycle ""
run_g
check "$G_RC" 1 "broken JSON blocks"
lacks "$G_OUT" "SKIP: fail-before-fix not enabled" "broken JSON is not skipped"
finish "TC-12 broken-json"

echo "TC-14: failures now are never exempt; the child's rc and result must agree"
begin
new_case tc14a
ln -s /tmp "$REPO/tests/linkdir"
gc "$REPO" add -A >/dev/null 2>&1
gc "$REPO" commit -q -m "link in base" >/dev/null 2>&1
gc "$REPO" rm -q --cached tests/linkdir >/dev/null 2>&1
rm "$REPO/tests/linkdir"
mkdir -p "$REPO/tests/linkdir"
printf 'x\n' > "$REPO/tests/linkdir/f.txt"
printf '#!/bin/bash\necho "FAIL: TC-Z1 always"\nexit 1\n' > "$REPO/tests/test-z.sh"
printf '#!/bin/bash\nif then\n' > "$REPO/tests/test-syntax.sh"
run_f_fp
check "$F_RES" "RESULT: FAILS_NOW" "now-side failure wins over an unusable base"
has "$F_OUT" "tests/test-syntax.sh" "syntax error counts as a failure now"
enable_key
mk_cycle "$EXEMPT_OK"
run_g
check "$G_RC" 1 "gate rc"
has "$G_OUT" "FAILS_NOW" "gate names the result"
finish "TC-14 fails-now"
begin
new_case tc14b
fix_x
gc "$REPO" branch -q -m main trunk >/dev/null 2>&1
enable_key
mk_cycle "$EXEMPT_OK"
run_g
check "$G_RC" 1 "no base blocks even with an exemption"
has "$G_OUT" "UNKNOWN" "gate names the result"
finish "TC-14 unknown-not-exempt"
nstub=0
for stub in "0|RESULT: NO_TESTS" "0|" "0|RESULT: MAYBE" "1|RESULT: PASS" "1|RESULT: MAYBE"; do
  begin
  nstub=$((nstub + 1))
  new_case "tc14stub$nstub"
  fix_x
  enable_key
  mk_cycle "$EXEMPT_OK"
  # 正本の gate を写し、隣の fail-before-fix.sh だけを決まった出力の stub に替える
  sdir="$CASE/gates"
  mkdir -p "$sdir"
  cp "$GATE" "$sdir/pre-commit-gate.sh"
  printf '#!/bin/bash\nprintf "%%s\\n" "%s"\nexit %s\n' "${stub#*|}" "${stub%%|*}" > "$sdir/fail-before-fix.sh"
  run_g "$sdir/pre-commit-gate.sh"
  check "$G_RC" 1 "stub rc=${stub%%|*} line='${stub#*|}' blocks"
  finish "TC-14 stub rc=${stub%%|*} line='${stub#*|}'"
done

echo "TC-15: renamed tests and names with spaces and non-ASCII"
begin
new_case tc15
fix_x
mv "$REPO/tests/test-old.sh" "$REPO/tests/test-ré name.sh"
write_test_x "tests/test-ré name.sh"
run_f_fp
check "$F_RC" 0 "rc"
check "$F_RES" "RESULT: PASS" "result"
has "$F_OUT" "tests/test-ré name.sh" "the renamed test is listed by its path"
finish "TC-15"

echo "TC-16: the document two levels above the repo is readable on both sides"
begin
new_case tc16
mkdir -p "$CASE/root/docs"
printf 'parent doc\n' > "$CASE/root/docs/test_architecture.md"
fix_x
cat > "$REPO/tests/test-x.sh" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
[ -f ../../docs/test_architecture.md ] || { echo "FAIL: TC-X1 parent doc missing"; exit 1; }
out="$(bash scripts/x.sh)"
if [ "$out" = good ]; then echo "PASS: TC-X1"; exit 0; fi
echo "FAIL: TC-X1 got $out"
exit 1
EOF
run_f_fp
check "$F_RC" 0 "rc"
check "$F_RES" "RESULT: PASS" "result"
lacks "$F_OUT" "parent doc missing" "parent doc is copied on both sides"
finish "TC-16"

echo "TC-17: commit skill calls pre-commit-gate.sh relative to its Base directory"
begin
COMMIT_MD="$BASE_DIR/skills/commit/SKILL.md"
line=$(grep -F 'bash "<commit の Base directory>/../../scripts/gates/pre-commit-gate.sh"' "$COMMIT_MD" || true)
if [ -z "$line" ]; then
  TC_OK=0
  TC_WHY=" [no pre-commit-gate.sh call in commit SKILL.md]"
fi
finish "TC-17"

echo "TC-18: index/worktree mismatch, .git file, and GIT_DIR from the environment"
begin
new_case tc18a
fix_x
write_test_x tests/test-x.sh
gc "$REPO" add tests/test-x.sh >/dev/null 2>&1
printf '#!/bin/bash\necho "PASS: changed after staging"\n' > "$REPO/tests/test-x.sh"
run_f_fp
check "$F_RES" "RESULT: UNKNOWN" "staged and unstaged differences"
new_case tc18b
gc "$REPO" worktree add -q "$CASE/wt" -b wt >/dev/null 2>&1
REPO_MAIN="$REPO"
REPO="$CASE/wt"
fix_x
write_test_x tests/test-x.sh
run_f
check "$F_RES" "RESULT: UNKNOWN" ".git is a file"
REPO="$REPO_MAIN"
new_case tc18c
fix_x
cat > "$REPO/tests/test-x.sh" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
git tag touched-by-test >/dev/null 2>&1
out="$(bash scripts/x.sh)"
if [ "$out" = good ]; then echo "PASS: TC-X1"; exit 0; fi
echo "FAIL: TC-X1 got $out"
exit 1
EOF
before="$(fp)"
F_OUT=$(GIT_DIR="$REPO/.git" GIT_WORK_TREE="$REPO" bash "$SCRIPT" "$REPO" 2>&1) && F_RC=0 || F_RC=$?
after="$(fp)"
check "$(printf '%s\n' "$F_OUT" | head -n 1)" "RESULT: PASS" "result with GIT_DIR set"
check "$after" "$before" "original repo unchanged with GIT_DIR set"
tags="$(git -C "$REPO" tag)"
check "$tags" "" "no tag written to the original repo"
finish "TC-18"

echo "TC-19: an exemption after the Progress Log section closes does not count"
new_case tc19
fix_x
enable_key
APP_L=$'- fail-before-fix: 対象外（付録の記録）\n'
for hd in "# Appendix" "## Appendix" "  ## Appendix" "   # Appendix"; do
  begin
  mk_cycle "$H5"$'\n- fail-before-fix: 対象外（x）\n'
  # 正しい entry を Progress Log の中に置かず、見出しで節を閉じた後ろへ移す
  mk_cycle "$hd"$'\n\n'"$H5"$'\n'"$APP_L"
  run_g
  check "$G_RC" 1 "appendix exemption rc ('$hd')"
  lacks "$G_OUT" "PASS: fail-before-fix: 対象外" "appendix exemption not accepted ('$hd')"
  finish "TC-19 closed by '$hd'"
done

echo "TC-20: a JSON key written with an escape still counts; NaN is broken JSON"
new_case tc20
fix_x
begin
BS='\'
enable_key "{\"fail${BS}u005fbefore_fix\": true}"
grep -F 'fail_before_fix' "$REPO/.claude/dev-crew.json" >/dev/null 2>&1 && { TC_OK=0; TC_WHY="$TC_WHY [fixture is not escaped]"; }
mk_cycle ""
run_g
check "$G_RC" 1 "escaped key enables the check"
lacks "$G_OUT" "SKIP: fail-before-fix not enabled" "escaped key is not skipped"
finish "TC-20 escaped-key"
for nv in NaN Infinity -Infinity; do
  begin
  enable_key "{\"fail_before_fix\": $nv}"
  mk_cycle ""
  run_g
  check "$G_RC" 1 "$nv blocks"
  lacks "$G_OUT" "SKIP: fail-before-fix not enabled" "$nv is not skipped"
  finish "TC-20 $nv"
done

echo "TC-21: a symlink under tests/ is UNKNOWN before NO_TESTS or any run"
begin
new_case tc21a
fix_x
printf 'data\n' > "$CASE/outside.txt"
ln -s "$CASE/outside.txt" "$REPO/tests/fixture.txt"
run_f_fp
check "$F_RES" "RESULT: UNKNOWN" "symlink-only change is UNKNOWN, not NO_TESTS"
new_case tc21b
fix_x
printf '#!/bin/bash\necho "FAIL: TC-L1 always"\nexit 7\n' > "$CASE/outside.sh"
ln -s "$CASE/outside.sh" "$REPO/tests/test-link.sh"
run_f_fp
check "$F_RES" "RESULT: UNKNOWN" "linked test is rejected before it runs"
finish "TC-21"

echo "TC-22: a fixture directory whose name ends with a newline is overlaid in place"
begin
new_case tc22
fix_x
mkdir -p "$REPO/tests/"$'nested\n'
printf 'v\n' > "$REPO/tests/"$'nested\n'"/value"
cat > "$REPO/tests/test-x.sh" <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/.." || exit 1
[ -f "tests/nested
/value" ] || { echo "FAIL: TC-X1 fixture missing"; exit 1; }
out="$(bash scripts/x.sh)"
if [ "$out" = good ]; then echo "PASS: TC-X1"; exit 0; fi
echo "FAIL: TC-X1 got $out"
exit 1
EOF
run_f_fp
check "$F_RES" "RESULT: PASS" "newline-ended parent directory"
finish "TC-22"

echo ""
echo "PASS: $PASS / FAIL: $FAIL"
[ "$FAIL" -eq 0 ]
