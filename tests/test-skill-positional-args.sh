#!/bin/bash
# test-skill-positional-args.sh - SKILL.md に位置引数の置換記号を書かない
#
# Claude Code は skill の本文を読み込むとき、$0・$1… と $ARGUMENTS を起動時の引数に置き換える。
# 本文の awk に $0 があると、モデルが読むコマンドが壊れる（commit skill で
# `$0 ~ /…/` が `Cycle ~ /…/` になっていた）。awk では `$ 0` と書けば置換されず、意味も同じ。
#
# TC-01: skills/ 以下の SKILL.md に `$<数字>` と `$ARGUMENTS` が無い
# TC-02: [Negative] 検出の型は `$0` と `$ARGUMENTS` に当たり、`$ 0` と `$CYCLE_DOC` には当たらない
# TC-03: commit skill の SEC・REC の awk が、fixture から REVIEW 節と PRE-RED GATE 節を正しく切り出す

set -euo pipefail

BASE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PASS=0
FAIL=0
PATTERN='\$([0-9]|ARGUMENTS)'

pass() { PASS=$((PASS + 1)); printf "  \033[32mPASS\033[0m %s\n" "$1"; }
fail() { FAIL=$((FAIL + 1)); printf "  \033[31mFAIL\033[0m %s\n" "$1"; }

echo "=== Skill Positional Args Tests ==="

# TC-01
echo ""
echo "TC-01: SKILL.md に位置引数の置換記号が無い"
files=()
while IFS= read -r f; do files+=("$f"); done < <(find "$BASE_DIR/skills" -name SKILL.md -type f | sort)
if [ "${#files[@]}" -eq 0 ]; then
  fail "TC-01: SKILL.md が 1 件も見つからない（検査が空振りする）"
else
  hits=$(grep -nE "$PATTERN" "${files[@]}" || true)
  if [ -z "$hits" ]; then
    pass "TC-01: ${#files[@]} 件の SKILL.md に置換記号なし"
  else
    fail "TC-01: 置換される記号がある（awk なら \$ 0 と書く）"
    printf '%s\n' "$hits" | sed "s|$BASE_DIR/||" | cut -c1-160
  fi
fi

# TC-02
echo ""
echo "TC-02: [Negative] 検出の型の当たり外れ"
neg_ok=1
for s in 'on=($0 ~ /x/)' 'substr($1,1,1)' 'args: $ARGUMENTS'; do
  printf '%s\n' "$s" | grep -qE "$PATTERN" || { neg_ok=0; echo "    当たるべきなのに外れた: $s"; }
done
for s in 'on=($ 0 ~ /x/)' '"$CYCLE_DOC"'; do
  if printf '%s\n' "$s" | grep -qE "$PATTERN"; then neg_ok=0; echo "    外れるべきなのに当たった: $s"; fi
done
if [ "$neg_ok" = 1 ]; then pass "TC-02: 型は置換記号だけに当たる"; else fail "TC-02: 型の当たり外れが違う"; fi

# TC-03
echo ""
echo "TC-03: commit skill の SEC・REC の awk の振る舞い"
SKILL="$BASE_DIR/skills/commit/SKILL.md"
sec_line=$(grep -m1 '^SEC=\$(awk' "$SKILL" || true)
rec_line=$(grep -m1 '^REC=\$(awk' "$SKILL" || true)
if [ -z "$sec_line" ] || [ -z "$rec_line" ]; then
  fail "TC-03: commit skill に SEC= / REC= の行が無い"
else
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  CYCLE_DOC="$tmp/cycle.md"
  cat > "$CYCLE_DOC" <<'EOF'
# fixture

## Progress Log

### 10:00 - PRE-RED GATE
- pre-red-gate: PASS
- Phase completed

### 11:00 - REVIEW
- Codex review: 直す 1 / 人間に戻す 0 / 記録のみ 0
- Phase completed

```
### 12:00 - REVIEW
- fence の中の偽の見出し
```

## Next Steps
EOF
  eval "$sec_line"
  eval "$rec_line"
  t3_ok=1
  grep -q 'Codex review: 直す 1' <<<"$SEC" || { t3_ok=0; echo "    SEC に REVIEW 節の中身が無い"; }
  grep -q 'Phase completed' <<<"$SEC" || { t3_ok=0; echo "    SEC に Phase completed が無い"; }
  grep -q 'pre-red-gate: PASS' <<<"$REC" || { t3_ok=0; echo "    REC に PRE-RED GATE 節の中身が無い"; }
  if grep -q 'REVIEW' <<<"$REC"; then t3_ok=0; echo "    REC が REVIEW 節まで取り込んだ"; fi
  if [ "$t3_ok" = 1 ]; then pass "TC-03: SEC と REC が正しい節を切り出す"; else fail "TC-03: 切り出しが違う"; fi
fi

echo ""
echo "=== Summary ==="
echo "PASS: $PASS / FAIL: $FAIL / TOTAL: $((PASS + FAIL))"
[ "$FAIL" -eq 0 ]
