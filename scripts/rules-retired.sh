#!/bin/bash
# rules-retired.sh - 上流で廃止した rule のうち、導入先の .claude/rules/ に残っているものを出す
#
# Usage: bash rules-retired.sh <導入先の root> <plugin の root>
#
# 入力: <plugin の root>/scripts/rules-retired.txt（1 行 1 名、空行と # で始まる行は無視）と、
#   <plugin の root>/docs/archive/rules-retired/<名前>（消す直前の版。onboard が差分を見せるのに使う）と、
#   <plugin の root>/docs/archive/rules-retired/<名前>.sha256（git の履歴にあるすべての版の sha256、1 行 1 版）
# 出力（stdout、タブ区切り）: 一覧の名前のうち導入先にあるものを `<名前>\t<状態>` で 1 行ずつ
#   same      過去のどれかの版とバイト単位で同じ（そのまま消してよい）。導入先はそれぞれ違う版で onboard しているので、
#             最後の版とだけ比べると、手を加えていない古い写しまで modified になる
#   modified  どの版とも違う（導入先が手を加えている。local- への移行を尋ねる）
#   link      導入先の root から .claude/rules/<名前> までの途中（.claude・.claude/rules を含む）か末端がリンク。
#             中身は読まない（共有ディレクトリへのリンクを通って導入先の外で消さないため）
# 「上流に無い」だけでは出さない（本体専用の post-approve.md や、導入先が足した独自の rule を消さないため）。
# local- で始まる名前と、上流の rules/ に戻った名前は、一覧にあっても出さない。
# 終了コード: 0 = 正常（.claude/rules が無ければ何も出さない）、2 = 引数の誤り・一覧や比較の基準が無いか読めない・
#   hash の道具が無い。比較の基準は導入先に無い名前の分も含めて全部を先に確かめる。
#   2 のときは何も出さない（出力は全部を確かめてから最後にまとめて出す。途中までの候補で削除を判断させない）

set -uo pipefail

usage() {
  echo "Usage: bash rules-retired.sh <adopter_root> <plugin_root>" >&2
  exit 2
}
die() {
  echo "ERROR: $*" >&2
  exit 2
}

[ $# -eq 2 ] || usage
adopter="$1"
plugin="$2"
[ -d "$adopter" ] || die "adopter root not found: $adopter"
[ -d "$plugin" ] || die "plugin root not found: $plugin"
list="$plugin/scripts/rules-retired.txt"
archive="$plugin/docs/archive/rules-retired"
[ -f "$list" ] && [ -r "$list" ] || die "retired list not found or unreadable: $list"
if command -v shasum >/dev/null 2>&1; then
  sha256() { shasum -a 256 <"$1" | cut -d' ' -f1; }
elif command -v sha256sum >/dev/null 2>&1; then
  sha256() { sha256sum <"$1" | cut -d' ' -f1; }
else
  die "neither shasum nor sha256sum is available"
fi

# 導入先の root から .claude/rules/<名前> までに リンクがあれば 0
on_link_path() { # name
  [ -L "$adopter/.claude" ] || [ -L "$adopter/.claude/rules" ] || [ -L "$adopter/.claude/rules/$1" ]
}

# 一覧の名前と比較の基準を、導入先を見る前に全部確かめる
names=()
while IFS= read -r name || [ -n "$name" ]; do
  case "$name" in '' | '#'*) continue ;; esac
  case "$name" in */* | . | ..) die "bad name in the retired list: $name" ;; esac
  [ -f "$archive/$name" ] && [ -r "$archive/$name" ] || die "last copy not found or unreadable: $archive/$name"
  [ -f "$archive/$name.sha256" ] && [ -r "$archive/$name.sha256" ] || die "hash list not found or unreadable: $archive/$name.sha256"
  grep -Eq '^[0-9a-f]{64}( |$)' "$archive/$name.sha256" || die "hash list has no hash: $archive/$name.sha256"
  names+=("$name")
done <"$list"

out=""
for name in ${names[@]+"${names[@]}"}; do
  case "$name" in local-*) continue ;; esac
  [ -e "$plugin/rules/$name" ] && continue
  if on_link_path "$name"; then
    # 在るかどうかだけ確かめる（stat だけで中身は読まない）。末端が壊れたリンクでも出す
    if [ -e "$adopter/.claude/rules/$name" ] || [ -L "$adopter/.claude/rules/$name" ]; then
      out="$out$name	link
"
    fi
    continue
  fi
  [ -d "$adopter/.claude/rules" ] || continue
  target="$adopter/.claude/rules/$name"
  [ -e "$target" ] || continue
  [ -f "$target" ] || die "not a regular file: $target"
  [ -r "$target" ] || die "cannot read $target"
  h="$(sha256 "$target")" || die "cannot hash $target"
  [ -n "$h" ] || die "cannot hash $target"
  if awk -v h="$h" '$1 == h {found = 1} END {exit found ? 0 : 1}' "$archive/$name.sha256"; then
    out="$out$name	same
"
  else
    out="$out$name	modified
"
  fi
done

printf '%s' "$out"
exit 0
