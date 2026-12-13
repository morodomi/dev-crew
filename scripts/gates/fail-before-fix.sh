#!/bin/bash
# fail-before-fix.sh - この cycle で変えたテストが、直す前の版で落ち、今の版で通るかを確かめる
#
# Usage: bash fail-before-fix.sh <repo_root> [--base <ref>]
#
# 何を確かめるか:
#   RED の「直す前に落ちることを確かめた」はモデルの申告だった。このスクリプトは、
#   基点（既定は refs/heads/main との merge-base）から作業ツリーまでに変わった tests/ のファイルを拾い、
#   tests/test-*.sh を今の版と直す前の版（基点の clone に変えたテストを重ねたもの）で流す。
#   pre-commit-gate.sh の検査 5 が、.claude/dev-crew.json で有効にした repo でだけ呼ぶ。
#
# 出力（stdout）:
#   1 行目 `RESULT: <語>`。2 行目以降に理由と、テストごとの rc、直す前の FAIL の行（各 10 行まで）
#   語（優先の順）:
#     FAILS_NOW      今の版で rc≠0 のテストがある
#     UNKNOWN        判定できない（基点が無い、.git がディレクトリでない、index と作業ツリーの食い違い、
#                    リンクや .. を含むパス、コピーや clone の失敗）
#     NO_TESTS       変えた tests/test-*.sh が無い
#     PASSES_BEFORE  直す前に「落ちる」テストが無い
#     PASS           今の版で全部通り、直す前に 1 本以上が「落ちる」
#   直す前の「落ちる」は rc≠0 かつ、色を除いた出力に先頭の語が FAIL の行があること。
#   FAIL の行の無い失敗（構文エラー・起動の失敗）は数えない。今の版は rc≠0 なら落ちる。
# 終了コード: PASS だけ 0。ほかの語は 1。引数の誤りは 2（stderr に Usage: の行）
#
# 設計:
#   - 両側とも使い捨てのコピーの上で流し、作業ツリーでは流さない。置き方は run-tests.sh の
#     build_snapshot と同じ（<W>/<side>/agents/dev-crew に repo、<W>/<side>/docs/ に repo の 2 つ上の
#     docs/test_architecture.md）。テストの TMPDIR は <W>/<side>/tmp
#   - 今の版を先に流す。直す前の版の用意に失敗しても、今の版の失敗を見落とさない
#   - commit されるのは index。index と作業ツリーの両方に差のあるパスがあると、確かめた内容と
#     commit が食い違うので判定しない
#   - .git がファイル（linked worktree）だと、コピーの中の git が元の git の状態に触れうるので判定しない

set -uo pipefail

usage() {
  echo "Usage: bash fail-before-fix.sh <repo_root> [--base <ref>]" >&2
  exit 2
}

root_arg=""
base_arg=""
while [ $# -gt 0 ]; do
  case "$1" in
    --base)
      [ $# -ge 2 ] || usage
      base_arg="$2"
      shift 2
      ;;
    -*) usage ;;
    *)
      [ -z "$root_arg" ] || usage
      root_arg="$1"
      shift
      ;;
  esac
done
[ -n "$root_arg" ] || usage

# 利用者の環境変数で pathspec の解釈や diff の出力が変わらないようにする（finding-in-diff.sh と同じ）
unset GIT_LITERAL_PATHSPECS GIT_GLOB_PATHSPECS GIT_NOGLOB_PATHSPECS GIT_ICASE_PATHSPECS \
  GIT_DIFF_OPTS GIT_EXTERNAL_DIFF

GATE_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
# shellcheck source=../lib/replay-tree.sh
. "$GATE_DIR/../lib/replay-tree.sh" || { echo "RESULT: UNKNOWN"; echo "reason: cannot load lib/replay-tree.sh"; exit 1; }

W=""
DETAILS=""
cleanup() {
  if [ -n "$W" ]; then
    rm -rf "$W"
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

detail() { printf '%s\n' "$*" >>"$DETAILS"; }

# 結果を出して終わる。W ができる前は理由だけを出す
finish() { # word [reason]
  printf 'RESULT: %s\n' "$1"
  if [ -n "${2:-}" ]; then
    printf 'reason: %s\n' "$2"
  fi
  if [ -n "$DETAILS" ] && [ -f "$DETAILS" ]; then
    cat "$DETAILS"
  fi
  if [ "$1" = PASS ]; then
    exit 0
  fi
  exit 1
}

replay_git_init || finish UNKNOWN "git rev-parse --local-env-vars failed"
replay_test_env

[ -d "$root_arg" ] || finish UNKNOWN "repo_root not found: $root_arg"
top="$(sgit -C "$root_arg" rev-parse --show-toplevel 2>/dev/null)" || finish UNKNOWN "not a git work tree: $root_arg"
[ -n "$top" ] || finish UNKNOWN "not a git work tree: $root_arg"

if [ -L "$top/.git" ] || [ ! -d "$top/.git" ]; then
  finish UNKNOWN ".git is not a directory (linked worktree or submodule)"
fi

if [ -n "$base_arg" ]; then
  base="$(sgit -C "$top" rev-parse --verify -q "$base_arg^{commit}" 2>/dev/null)" || finish UNKNOWN "base not found: $base_arg"
else
  base="$(sgit -C "$top" merge-base HEAD refs/heads/main 2>/dev/null)" || finish UNKNOWN "no merge-base with refs/heads/main"
fi
[ -n "$base" ] || finish UNKNOWN "base not found"

# TMPDIR が repo の中なら /tmp に倒す（run-tests.sh と同じ。コピーが自分自身を含まないように）
tmpbase="${TMPDIR:-/tmp}"
tmpbase="${tmpbase%/}"
[ -n "$tmpbase" ] || tmpbase="/tmp"
top_real="$(CDPATH= cd "$top" && pwd -P)"
tmp_real="$(CDPATH= cd "$tmpbase" 2>/dev/null && pwd -P)" || tmp_real=""
case "$tmp_real" in
  "$top_real" | "$top_real"/*) tmpbase="/tmp" ;;
esac
W="$(mktemp -d "$tmpbase/fail-before-fix.XXXXXX")" || { W=""; finish UNKNOWN "mktemp failed"; }
DETAILS="$W/details"
: >"$DETAILS"

# index と作業ツリーの食い違い（XY がどちらも空白でない。rename の元のパスの欄は飛ばす）
if ! sgit -C "$top" status --porcelain=v1 -z --untracked-files=no >"$W/status" 2>/dev/null; then
  finish UNKNOWN "git status failed"
fi
mismatch=""
skip_next=0
while IFS= read -r -d '' rec; do
  if [ "$skip_next" -eq 1 ]; then
    skip_next=0
    continue
  fi
  x="${rec:0:1}"
  y="${rec:1:1}"
  case "$x" in R | C) skip_next=1 ;; esac
  if [ "$x" != " " ] && [ "$y" != " " ]; then
    mismatch="${rec:3}"
    break
  fi
done <"$W/status"
[ -z "$mismatch" ] || finish UNKNOWN "index and work tree differ: $mismatch (stage or restore it)"

# 対象: 基点から作業ツリーまでに追加・変更された tests/ のファイルと、未追跡の tests/ のファイル
if ! sgit -C "$top" diff -z --name-only --no-renames --diff-filter=d --no-ext-diff --no-textconv \
  "$base" -- tests/ >"$W/changed" 2>/dev/null; then
  finish UNKNOWN "git diff failed"
fi
if ! sgit -C "$top" ls-files -z --others --exclude-standard -- tests/ >>"$W/changed" 2>/dev/null; then
  finish UNKNOWN "git ls-files failed"
fi

files=()
runs=()
bad_path=""
while IFS= read -r -d '' p; do
  [ -n "$p" ] || continue
  files+=("$p")
  case "/$p/" in
    */../* | */./* | //*) bad_path="${bad_path:-path with . or ..: $p}" ;;
  esac
  case "$p" in
    tests/test-*.sh)
      case "${p#tests/}" in
        */*) ;;
        *) runs+=("$p") ;;
      esac
      ;;
  esac
done <"$W/changed"

[ -z "$bad_path" ] || finish UNKNOWN "$bad_path"
# リンクは何も流す前に拒む（NO_TESTS で通さず、リンク先のスクリプトも走らせない）
for p in ${files[@]+"${files[@]}"}; do
  if path_has_symlink "$top" "$p"; then
    finish UNKNOWN "a changed file under tests/ is or sits under a symlink: $p"
  fi
  [ -f "$top/$p" ] || finish UNKNOWN "a changed path under tests/ is not a regular file: $p"
done

[ "${#runs[@]}" -gt 0 ] || finish NO_TESTS "no changed tests/test-*.sh since ${base:0:12}"

parent_doc="$(CDPATH= cd "$top/../.." 2>/dev/null && pwd)/docs/test_architecture.md"
make_side() { # side -> <W>/<side>/agents/dev-crew の親までを作る
  mkdir -p "$W/$1/agents" "$W/$1/docs" "$W/$1/tmp" || return 1
  if [ -f "$parent_doc" ]; then
    cp -p "$parent_doc" "$W/$1/docs/test_architecture.md" || return 1
  fi
}

run_one() { # side relpath out -> rc を出す
  local dir="$W/$1/agents/dev-crew" rc=0
  (CDPATH= cd "$dir" && exec env "${REPLAY_TEST_ENV[@]}" TMPDIR="$W/$1/tmp" bash "$2") >"$3" 2>&1 </dev/null || rc=$?
  printf '%s\n' "$rc"
}

fail_lines() { # out -> 色を除いた FAIL の行
  strip_ansi "$1" "$1.plain"
  LC_ALL=C grep -E '^[[:space:]]*FAIL([[:space:]:]|$)' "$1.plain" || true
}

# 今の版
make_side now || finish UNKNOWN "cannot prepare the work tree copy"
cp -Rp "$top" "$W/now/agents/dev-crew" 2>/dev/null || finish UNKNOWN "cannot copy the work tree"
fails_now=0
i=0
for t in "${runs[@]}"; do
  i=$((i + 1))
  rc="$(run_one now "$t" "$W/now.$i")"
  detail "now	$t	rc=$rc"
  if [ "$rc" -ne 0 ]; then
    fails_now=1
    strip_ansi "$W/now.$i" "$W/now.$i.plain"
    head -n 10 "$W/now.$i.plain" | sed 's/^/  /' >>"$DETAILS"
  fi
done
[ "$fails_now" -eq 0 ] || finish FAILS_NOW "a changed test fails on the current work tree"

# 直す前の版: 基点の clone に変えた tests/ のファイルを重ねる
make_side pre || finish UNKNOWN "cannot prepare the base clone"
pre_dir="$W/pre/agents/dev-crew"
replay_clone "$top" "$base" "$pre_dir" || finish UNKNOWN "cannot clone the base ${base:0:12}"
for p in "${files[@]}"; do
  if path_has_symlink "$pre_dir" "$p"; then
    finish UNKNOWN "the base has a symlink on the path of $p"
  fi
  # $(dirname) は末尾の改行を落とすので、パスの文字列から親を取る（p は必ず tests/ の下）
  mkdir -p "$pre_dir/${p%/*}" 2>/dev/null || finish UNKNOWN "cannot create the parent of $p in the base clone"
  cp -p "$top/$p" "$pre_dir/$p" 2>/dev/null || finish UNKNOWN "cannot overlay $p on the base clone"
done

fails_before=0
i=0
for t in "${runs[@]}"; do
  i=$((i + 1))
  rc="$(run_one pre "$t" "$W/pre.$i")"
  fl="$(fail_lines "$W/pre.$i")"
  n=0
  if [ -n "$fl" ]; then
    n="$(printf '%s\n' "$fl" | wc -l | tr -d ' ')"
  fi
  detail "before	$t	rc=$rc	fail-lines=$n"
  if [ -n "$fl" ]; then
    printf '%s\n' "$fl" | head -n 10 | sed 's/^/  /' >>"$DETAILS"
  fi
  if [ "$rc" -ne 0 ] && [ "$n" -gt 0 ]; then
    fails_before=$((fails_before + 1))
  fi
done

if [ "$fails_before" -eq 0 ]; then
  finish PASSES_BEFORE "no changed test fails with a FAIL line before the fix (base ${base:0:12})"
fi
finish PASS "$fails_before of ${#runs[@]} changed tests fail before the fix (base ${base:0:12})"
