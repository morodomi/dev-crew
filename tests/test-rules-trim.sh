#!/bin/bash
# test-rules-trim.sh - R3a（rules から一般的な注意を削る）の契約と scripts/rules-retired.sh の動き
#
# TC-01: rules/ と .claude/rules/ の並び（消した 4 本が無く、残す 9 本がある）
# TC-02: rules の合計は 400 行以下
# TC-03: codify-landing の未着地は 0。台帳の R3 の行の id は rules に残っていない
# TC-04: 消した 4 本を rules/<名前> の形で名指しする参照が残らない
# TC-05: rules-retired.sh は廃止の一覧の名前だけを same / modified で出す
# TC-06: .claude/rules が無ければ出力なし rc 0、引数や一覧・最後の版の欠けは rc 2
# TC-07: 末端か途中のリンクは link。空白を含む名前とコメントの行
# TC-08: onboard の手順が rules-retired.sh を Base directory からの相対で呼び、移行と残す条件を書く
# TC-09: 廃止の一覧の名前は rules に無く、最後の版がある
# TC-10: spec は local-plan-discipline.md を読む一文を残し、codify-insight と台帳が R3 の理由を挙げる
# TC-11: 最後の版が読めなければ何も出さず rc 2
#
# `cmd | grep -q` は pipefail 下で使わず、>/dev/null か変数経由で照合する。

set -uo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

SCRIPT="$BASE_DIR/scripts/rules-retired.sh"
RETIRED=(test-patterns.md shell-scripts.md plan-discipline.md multi-file-consistency.md)
KEPT=(state-ownership.md skill-authoring.md git-conventions.md git-safety.md security.md
  agent-prompts.md doc-mutations.md integration-verification.md review-triage.md)

TMP="$(mktemp -d)"
trap 'chmod -R u+rwx "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT

echo "=== rules trim (R3a) Tests ==="

# TC-01
echo ""
echo "TC-01: rules/ and .claude/rules/ hold exactly the kept files"
why=""
for d in rules .claude/rules; do
  for f in "${RETIRED[@]}"; do [ -e "$BASE_DIR/$d/$f" ] && why="$why [$d/$f still exists]"; done
  for f in "${KEPT[@]}"; do [ -f "$BASE_DIR/$d/$f" ] || why="$why [$d/$f missing]"; done
done
extra=$(cd "$BASE_DIR/rules" && ls *.md)
for f in $extra; do
  case " ${KEPT[*]} " in *" $f "*) ;; *) why="$why [unexpected rules/$f]" ;; esac
done
[ -z "$why" ] && pass "TC-01" || fail "TC-01$why"

# TC-02
echo ""
echo "TC-02: rules total at most 400 lines"
total=$(cat "$BASE_DIR"/rules/*.md | wc -l | tr -d ' ')
[ "$total" -le 400 ] && pass "TC-02 ($total lines)" || fail "TC-02: $total lines"

# TC-03
echo ""
echo "TC-03: no unlanded codified insight; R3 ledger ids are gone from rules"
why=""
cnt=$(bash "$BASE_DIR/scripts/codify-landing.sh" "$BASE_DIR" --count 2>/dev/null)
[ "$cnt" = 0 ] || why="$why [unlanded=$cnt]"
r3=$(grep -E '^- [0-9]{8}_[0-9]{4} #[0-9]+ — R3 で削った' "$BASE_DIR/docs/codify-withdrawn.md" || true)
[ -n "$r3" ] || why="$why [no R3 ledger lines]"
while IFS= read -r line; do
  [ -n "$line" ] || continue
  id=$(printf '%s\n' "$line" | sed -E 's/^- ([0-9]{8}_[0-9]{4}) #([0-9]+).*/\1 #\2/')
  if grep -F -- "$id" "$BASE_DIR"/rules/*.md >/dev/null 2>&1; then why="$why [$id still cited in rules]"; fi
  case "$line" in *docs/cycles/20261217_1038_r3a-rules-trim.md*) ;; *) why="$why [$id lacks the cycle path]" ;; esac
done <<<"$r3"
[ -z "$why" ] && pass "TC-03" || fail "TC-03$why"

# TC-04
echo ""
echo "TC-04: no reference names a retired rule as rules/<name>"
pat='(^|[^A-Za-z0-9_-])(\.claude/)?rules/(test-patterns|shell-scripts|plan-discipline|multi-file-consistency)\.md'
hits=$(cd "$BASE_DIR" && grep -rnE "$pat" skills agents scripts hooks AGENTS.md CLAUDE.md README.md CONSTITUTION.md docs/*.md 2>/dev/null \
  | grep -vE '^(scripts/rules-retired\.txt|docs/codify-withdrawn\.md|docs/STATUS\.md):' || true)
# 台帳（消した rule の名前を書く）と STATUS の完了の表は過去の記録なので除く
[ -z "$hits" ] && pass "TC-04" || fail "TC-04: $(printf '%s\n' "$hits" | head -5 | tr '\n' ' ')"

# --- rules-retired.sh の fixture ----------------------------------------------
sha_of() { # text -> sha256 の 16 進（shasum が無ければ sha256sum）
  if command -v shasum >/dev/null 2>&1; then printf '%s' "$1" | shasum -a 256 | cut -d' ' -f1
  else printf '%s' "$1" | sha256sum | cut -d' ' -f1; fi
}
file_sha() { # file -> sha256 の 16 進
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 <"$1" | cut -d' ' -f1
  else sha256sum <"$1" | cut -d' ' -f1; fi
}
# archive に最後の版と、過去のすべての版の sha256 の一覧（<名前>.sha256、1 行 1 版）を置く
put_archive() { # plugin name last-body [older-body...]
  local p="$1" n="$2" body
  shift 2
  printf '%s' "$1" >"$p/docs/archive/rules-retired/$n"
  : >"$p/docs/archive/rules-retired/$n.sha256"
  for body in "$@"; do printf '%s  v\n' "$(sha_of "$body")" >>"$p/docs/archive/rules-retired/$n.sha256"; done
}
mk_plugin() { # dir
  mkdir -p "$1/rules" "$1/scripts" "$1/docs/archive/rules-retired"
  printf 'a\n' >"$1/rules/a.md"
  printf '# retired\nold.md\nedited.md\n' >"$1/scripts/rules-retired.txt"
  put_archive "$1" old.md $'old body\n' $'old body\n' $'older body v1\n'
  put_archive "$1" edited.md $'edited body\n' $'edited body\n'
}
run_rr() { # adopter plugin -> RR_OUT RR_RC
  RR_RC=0
  RR_OUT=$(bash "$SCRIPT" "$1" "$2" 2>/dev/null) || RR_RC=$?
}

# TC-05
echo ""
echo "TC-05: only retired names present in the adopter are reported, as same or modified"
P="$TMP/p5"; A="$TMP/a5"
mk_plugin "$P"
mkdir -p "$A/.claude/rules"
printf 'a\n' >"$A/.claude/rules/a.md"
printf 'old body\n' >"$A/.claude/rules/old.md"
printf 'edited body\nmy own line\n' >"$A/.claude/rules/edited.md"
printf 'x\n' >"$A/.claude/rules/post-approve.md"
printf 'mine\n' >"$A/.claude/rules/mine.md"
printf 'local\n' >"$A/.claude/rules/local-x.md"
run_rr "$A" "$P"
want=$(printf 'edited.md\tmodified\nold.md\tsame')
got=$(printf '%s\n' "$RR_OUT" | sort)
why=""
{ [ "$RR_RC" -eq 0 ] && [ "$got" = "$want" ]; } || why="$why [rc=$RR_RC out=$RR_OUT]"
# 古い版の dev-crew で onboard した導入先の、手を加えていない写しは same（最後の版とは違うが過去の版に一致）
A5b="$TMP/a5b"; mkdir -p "$A5b/.claude/rules"
printf 'older body v1\n' >"$A5b/.claude/rules/old.md"
run_rr "$A5b" "$P"
{ [ "$RR_RC" -eq 0 ] && [ "$RR_OUT" = "$(printf 'old.md\tsame')" ]; } || why="$why [older version: rc=$RR_RC out=$RR_OUT]"
# 上流の rules/ に同じ名前が戻っていれば出さない
P5c="$TMP/p5c"; mk_plugin "$P5c"; printf 'back\n' >"$P5c/rules/old.md"
run_rr "$A" "$P5c"
{ [ "$RR_RC" -eq 0 ] && [ "$RR_OUT" = "$(printf 'edited.md\tmodified')" ]; } || why="$why [reintroduced: rc=$RR_RC out=$RR_OUT]"
[ -z "$why" ] && pass "TC-05" || fail "TC-05$why"

# TC-06
echo ""
echo "TC-06: no .claude/rules is quiet rc 0; bad arguments or a missing list or archive are rc 2"
why=""
mkdir -p "$TMP/a6"
run_rr "$TMP/a6" "$P"
{ [ "$RR_RC" -eq 0 ] && [ -z "$RR_OUT" ]; } || why="$why [no .claude/rules: rc=$RR_RC out=$RR_OUT]"
rc=0; bash "$SCRIPT" "$TMP/a6" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 2 ] || why="$why [one arg rc=$rc]"
P6="$TMP/p6"; mk_plugin "$P6"; rm "$P6/scripts/rules-retired.txt"
run_rr "$A" "$P6"; [ "$RR_RC" -eq 2 ] || why="$why [no list rc=$RR_RC]"
P6b="$TMP/p6b"; mk_plugin "$P6b"; rm "$P6b/docs/archive/rules-retired/old.md"
run_rr "$A" "$P6b"; { [ "$RR_RC" -eq 2 ] && [ -z "$RR_OUT" ]; } || why="$why [no archive rc=$RR_RC out=$RR_OUT]"
P6c="$TMP/p6c"; mk_plugin "$P6c"; rm "$P6c/docs/archive/rules-retired/old.md.sha256"
run_rr "$A" "$P6c"; { [ "$RR_RC" -eq 2 ] && [ -z "$RR_OUT" ]; } || why="$why [no hash list rc=$RR_RC out=$RR_OUT]"
[ -z "$why" ] && pass "TC-06" || fail "TC-06$why"

# TC-07
echo ""
echo "TC-07: links on the path are reported as link and never as same"
why=""
P7="$TMP/p7"; mk_plugin "$P7"
printf '# a comment\nwith space.md\n' >>"$P7/scripts/rules-retired.txt"
put_archive "$P7" "with space.md" $'spaced\n' $'spaced\n'
A7="$TMP/a7"; mkdir -p "$A7/.claude/rules" "$TMP/outside7"
printf 'old body\n' >"$TMP/outside7/old.md"
ln -s "$TMP/outside7/old.md" "$A7/.claude/rules/old.md"
printf 'spaced\n' >"$A7/.claude/rules/with space.md"
run_rr "$A7" "$P7"
want=$(printf 'old.md\tlink\nwith space.md\tsame')
got=$(printf '%s\n' "$RR_OUT" | sort)
{ [ "$RR_RC" -eq 0 ] && [ "$got" = "$want" ]; } || why="$why [leaf link: rc=$RR_RC out=$RR_OUT]"
A7b="$TMP/a7b"; mkdir -p "$A7b/.claude" "$TMP/shared7/rules"
printf 'old body\n' >"$TMP/shared7/rules/old.md"
ln -s "$TMP/shared7/rules" "$A7b/.claude/rules"
run_rr "$A7b" "$P7"
{ [ "$RR_RC" -eq 0 ] && [ "$RR_OUT" = "$(printf 'old.md\tlink')" ]; } || why="$why [dir link: rc=$RR_RC out=$RR_OUT]"
[ -f "$TMP/shared7/rules/old.md" ] || why="$why [shared file touched]"
[ -z "$why" ] && pass "TC-07" || fail "TC-07$why"

# TC-11
echo ""
echo "TC-11: an unreadable archive copy yields no output and rc 2"
P11="$TMP/p11"; mk_plugin "$P11"
A11="$TMP/a11"; mkdir -p "$A11/.claude/rules"
printf 'old body\n' >"$A11/.claude/rules/old.md"
printf 'edited body\n' >"$A11/.claude/rules/edited.md"
# 導入先に無い名前の基準が読めなくても、ほかの候補を出さない（基準は全部を先に確かめる）
A11b="$TMP/a11b"; mkdir -p "$A11b/.claude/rules"
printf 'old body\n' >"$A11b/.claude/rules/old.md"
chmod 000 "$P11/docs/archive/rules-retired/edited.md.sha256"
if [ -r "$P11/docs/archive/rules-retired/edited.md.sha256" ]; then
  echo "  SKIP TC-11: running as a user who can read mode 000 files"
else
  why=""
  run_rr "$A11" "$P11"
  { [ "$RR_RC" -eq 2 ] && [ -z "$RR_OUT" ]; } || why="$why [present: rc=$RR_RC out=$RR_OUT]"
  run_rr "$A11b" "$P11"
  { [ "$RR_RC" -eq 2 ] && [ -z "$RR_OUT" ]; } || why="$why [absent: rc=$RR_RC out=$RR_OUT]"
  [ -z "$why" ] && pass "TC-11" || fail "TC-11$why"
fi
chmod 644 "$P11/docs/archive/rules-retired/edited.md.sha256"

# TC-08
echo ""
echo "TC-08: onboard calls rules-retired.sh from its Base directory and states the migration rules"
REF="$BASE_DIR/skills/onboard/reference.md"
why=""
# 第 2 引数（plugin の root）まで含めて固定する。`.` に変わると導入先から一覧が見つからない
grep -F 'bash "<onboard の Base directory>/../../scripts/rules-retired.sh" . "<onboard の Base directory>/../.."' "$REF" >/dev/null || why="$why [call form]"
for phrase in 'rc 0' 'local-<名前>' 'paths:' '書き込みに失敗' 'リンク' '残す' '<onboard の Base directory>/../../docs/archive/rules-retired/' 'paths: が違う'; do
  sec=$(awk '/rules-retired\.sh/{on=1} on{print} on&&/^## /{exit}' "$REF")
  printf '%s\n' "$sec" | grep -F -- "$phrase" >/dev/null || why="$why [missing: $phrase]"
done
[ -z "$why" ] && pass "TC-08" || fail "TC-08$why"

# TC-09
echo ""
echo "TC-09: every retired name is gone from rules and has a last copy"
why=""
LIST="$BASE_DIR/scripts/rules-retired.txt"
if [ ! -f "$LIST" ]; then
  why=" [scripts/rules-retired.txt missing]"
else
  n=0
  while IFS= read -r name; do
    case "$name" in '' | '#'*) continue ;; esac
    n=$((n + 1))
    [ -e "$BASE_DIR/rules/$name" ] && why="$why [rules/$name exists]"
    [ -e "$BASE_DIR/.claude/rules/$name" ] && why="$why [.claude/rules/$name exists]"
    [ -s "$BASE_DIR/docs/archive/rules-retired/$name" ] || why="$why [no archive for $name]"
    # 過去のすべての版の sha256（git の履歴の rules/<名前> の版の数と同じ行数）と、最後の版の hash を含む
    hl="$BASE_DIR/docs/archive/rules-retired/$name.sha256"
    if [ ! -s "$hl" ]; then
      why="$why [no hash list for $name]"
    else
      nver=$(git -C "$BASE_DIR" log --format=%H -- "rules/$name" | while read -r c; do
        git -C "$BASE_DIR" cat-file -e "$c:rules/$name" 2>/dev/null && echo "$c"; done | wc -l | tr -d ' ')
      nhash=$(grep -cE '^[0-9a-f]{64}  ' "$hl")
      [ "$nhash" -eq "$nver" ] || why="$why [$name: $nhash hashes for $nver versions]"
      lastsum=$(file_sha "$BASE_DIR/docs/archive/rules-retired/$name")
      grep -F "$lastsum" "$hl" >/dev/null || why="$why [$name: last version hash missing]"
    fi
  done <"$LIST"
  [ "$n" -eq 4 ] || why="$why [expected 4 names, got $n]"
fi
[ -z "$why" ] && pass "TC-09" || fail "TC-09$why"

# TC-10
echo ""
echo "TC-10: spec keeps the local plan-discipline read; codify-insight and the ledger name the R3 reason"
why=""
SPEC="$BASE_DIR/skills/spec/SKILL.md"
grep -F 'local-plan-discipline.md' "$SPEC" >/dev/null || why="$why [spec lost local-plan-discipline.md]"
if grep -E '(^|[^-])plan-discipline\.md' "$SPEC" | grep -v 'local-plan-discipline' >/dev/null; then
  why="$why [spec still names the upstream plan-discipline.md]"
fi
grep -F 'R3 で削った' "$BASE_DIR/skills/codify-insight/reference.md" >/dev/null || why="$why [codify-insight lacks the R3 reason]"
head -8 "$BASE_DIR/docs/codify-withdrawn.md" | grep -F 'R3 で削った' >/dev/null || why="$why [ledger policy lacks the R3 reason]"
[ -z "$why" ] && pass "TC-10" || fail "TC-10$why"

echo ""
echo "=== Summary ==="
echo "PASS: $PASS / FAIL: $FAIL / TOTAL: $((PASS + FAIL))"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
