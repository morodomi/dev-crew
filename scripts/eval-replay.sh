#!/bin/bash
# eval-replay.sh - 事故のセットを過去の commit に再生し、検査が事故を止められたかを判定する
#
# Usage: bash eval-replay.sh <repo_root> <set.tsv> [--case <id>] [--check '<cmd>' [--expect-out '<断片>']]
#
# 入力:
#   set.tsv: タブ区切り 7 列、1 行目はヘッダ `id source pre fix tests fires expect`。
#   tests は fix から取るテストのパス（空白区切り）。`-` は再生しない（対象外）。
#   fires は `;` 区切りの `<テストのパス>::<断片>`。断片は直す前の FAIL の行に出る固定文字列。
#   expect は期待する指摘の 1 行（採点用。このスクリプトは読まない）。
# 出力（stdout、タブ区切り）:
#   再生:    <id> <結果> <詳細>。結果は 発火 / 発火せず / 判定できない / 対象外
#   --check: <id> pre=<結果> fix=<結果> を各ケースに、最後に repo_root での current <結果>
#   --check は各 checkout をカレントにして bash -c '<cmd>' を流す。rc 1 だけが発火、
#   rc 0 は発火せず、それ以外（起動・準備の失敗）は判定できない。--expect-out を付けると、
#   rc 1 で出力に断片があるときだけ発火にする（入力が無いときも rc 1 を返す検査を区別するため）。
# 終了コード:
#   再生:    発火と対象外だけなら 0、発火せず・判定できないが 1 件でもあれば 1
#   --check: 正常に流れたら 0
#   引数・セットの書式の誤り: 2（stderr に Usage: か ERROR: の行）
#
# 設計:
#   tree は commit ごとの clone --shared（履歴付き）。git を使う検査が過去の版でも動き、元の repo を変えない。
#   再生では fix のテストを pre の checkout に上書きする。pre に弱い版の同じテストがあっても、
#   fix で強くしたテストで判定するため。
#   スクリプト自身の git は、環境変数（GIT_DIR・GIT_OBJECT_DIRECTORY など）と利用者の git 設定を外して流す。
#   再生するテストと --check の cmd は利用者の環境のまま流す（テストの一時 repo が user.name などに頼るため）。
#   fires は断片の直後が英数字なら一致にしない（TC-R1 が TC-R16 の行に一致しないように）。

set -euo pipefail
set -f

usage() {
  echo "Usage: bash eval-replay.sh <repo_root> <set.tsv> [--case <id>] [--check '<cmd>' [--expect-out '<fragment>']]" >&2
}
die() {
  echo "ERROR: $*" >&2
  exit 2
}

R_FIRE="発火"
R_NOFIRE="発火せず"
R_UNK="判定できない"
R_NA="対象外"

root_arg=""
set_file=""
only_case=""
check_cmd=""
have_check=0
expect_out=""
have_expect=0
npos=0
while [ $# -gt 0 ]; do
  case "$1" in
    --case)
      [ $# -ge 2 ] || { usage; exit 2; }
      only_case="$2"
      shift 2
      ;;
    --check)
      [ $# -ge 2 ] || { usage; exit 2; }
      check_cmd="$2"
      have_check=1
      shift 2
      ;;
    --expect-out)
      [ $# -ge 2 ] || { usage; exit 2; }
      expect_out="$2"
      have_expect=1
      shift 2
      ;;
    -*)
      usage
      exit 2
      ;;
    *)
      if [ "$npos" -eq 0 ]; then
        root_arg="$1"
      elif [ "$npos" -eq 1 ]; then
        set_file="$1"
      else
        usage
        exit 2
      fi
      npos=$((npos + 1))
      shift
      ;;
  esac
done
[ "$npos" -eq 2 ] || { usage; exit 2; }
if [ "$have_expect" -eq 1 ] && [ "$have_check" -eq 0 ]; then
  usage
  exit 2
fi

case "$expect_out" in
  *$'\n'*) die "--expect-out must be a single line" ;;
esac

[ -d "$root_arg" ] || die "repo_root not found: $root_arg"
root="$(CDPATH= cd "$root_arg" && pwd)" || die "cannot enter repo_root: $root_arg"
[ -f "$set_file" ] || die "set file not found: $set_file"

# 書式の検証（再生を始める前にすべて確かめる）
header="$(head -n 1 "$set_file")"
want_header="$(printf 'id\tsource\tpre\tfix\ttests\tfires\texpect')"
[ "$header" = "$want_header" ] || die "header must be: id<TAB>source<TAB>pre<TAB>fix<TAB>tests<TAB>fires<TAB>expect"
bad_line="$(awk -F'\t' 'NR>1 && length($0)>0 && NF!=7 {print NR; exit}' "$set_file")"
[ -z "$bad_line" ] || die "line $bad_line: expected 7 tab-separated columns"
# fires の形は再生より前に全行で確かめる。後段で気づくと前のケースの出力だけが残る
bad_fires="$(awk -F'\t' '
  NR>1 && length($0)>0 {
    tests = $5; fires = $6
    if (tests == "-") {
      if (fires != "-") { print NR ": tests が - のとき fires は - にする"; exit }
      next
    }
    if (fires == "" || fires == "-") { print NR ": fires が空か -"; exit }
    np = split(fires, pairs, ";")
    nt = split(tests, tl, " ")
    for (i = 1; i <= np; i++) {
      x = index(pairs[i], "::")
      if (x == 0) { print NR ": fires に :: が無い: " pairs[i]; exit }
      p = substr(pairs[i], 1, x - 1)
      frag = substr(pairs[i], x + 2)
      if (frag == "") { print NR ": fires の断片が空: " p; exit }
      ok = 0
      for (j = 1; j <= nt; j++) if (tl[j] == p) ok = 1
      if (!ok) { print NR ": fires のテストが tests に無い: " p; exit }
    }
  }' "$set_file")"
[ -z "$bad_fires" ] || die "line $bad_fires"
rows="$(awk 'NR>1 && length($0)>0' "$set_file")"
if [ -n "$only_case" ]; then
  if ! printf '%s\n' "$rows" | ID="$only_case" awk -F'\t' '$1 "" == ENVIRON["ID"] ""{f=1} END{exit f?0:1}'; then
    die "unknown case id: $only_case"
  fi
fi

# git の環境変数と利用者の設定を外して流す
GIT_LOCAL_VARS="$(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git rev-parse --local-env-vars)" \
  || die "git rev-parse --local-env-vars failed"
SGIT_ENV=()
for v in $GIT_LOCAL_VARS; do
  SGIT_ENV+=(-u "$v")
done
SGIT_ENV+=(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1)
sgit() {
  env "${SGIT_ENV[@]}" git "$@"
}

WORK=""
cleanup() {
  if [ -n "$WORK" ]; then
    rm -rf "$WORK"
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
WORK="$(mktemp -d "${TMPDIR:-/tmp}/eval-replay.XXXXXX")" || die "mktemp failed"

OVERALL=0

field() { # line column
  printf '%s\n' "$1" | awk -F'\t' -v c="$2" '{print $c}'
}

commit_exists() {
  sgit -C "$root" cat-file -e "$1^{commit}" >/dev/null 2>&1
}

make_tree() { # commit -> 作った checkout のパスを出力
  local c="$1" d
  d="$(mktemp -d "$WORK/t.XXXXXX")" || return 1
  sgit clone --quiet --shared --no-checkout --template= "$root" "$d" >/dev/null 2>&1 </dev/null || return 1
  sgit -C "$d" -c core.hooksPath=/dev/null -c advice.detachedHead=false \
    checkout --quiet --detach "$c" >/dev/null 2>&1 </dev/null || return 1
  printf '%s\n' "$d"
}

emit() { # id result detail
  printf '%s\t%s\t%s\n' "$1" "$2" "$3"
  case "$2" in
    "$R_FIRE" | "$R_NA") ;;
    *) OVERALL=1 ;;
  esac
}

frag_in_fail_lines() { # file fragment -> yes / no
  local plain="$1.plain"
  LC_ALL=C sed $'s/\033\\[[0-9;]*m//g' "$1" >"$plain"
  FRAG="$2" LC_ALL=C awk '
    BEGIN { frag = ENVIRON["FRAG"]; n = length(frag); found = 0 }
    $0 ~ /^[[:space:]]*FAIL([[:space:]]|$)/ {
      s = $0
      while (n > 0 && (i = index(s, frag)) > 0) {
        nxt = substr(s, i + n, 1)
        if (nxt == "" || nxt !~ /[A-Za-z0-9]/) { found = 1; break }
        s = substr(s, i + 1)
      }
    }
    END { print (found ? "yes" : "no") }
  ' "$plain"
}

# checkout の中のパスがリンクをたどって clone の外へ書き込むのを防ぐ。親ディレクトリも自身も見る
path_has_symlink() { # dir relpath -> リンクがあれば 0
  local cur="$1" rest="$2" comp
  while [ -n "$rest" ]; do
    comp="${rest%%/*}"
    case "$rest" in
      */*) rest="${rest#*/}" ;;
      *) rest="" ;;
    esac
    [ -n "$comp" ] || continue
    cur="$cur/$comp"
    if [ -L "$cur" ]; then
      return 0
    fi
  done
  return 1
}

replay_case() { # id pre fix tests fires
  local id="$1" pre="$2" fix="$3" tests="$4" fires="$5"
  local c t idx rc pre_dir fix_dir pre_failed rest pair fpath frag i found_idx pdir

  if [ "$tests" = "-" ]; then
    emit "$id" "$R_NA" "-"
    return 0
  fi

  for c in "$pre" "$fix"; do
    if ! commit_exists "$c"; then
      emit "$id" "$R_UNK" "commit が無い: ${c:0:12}"
      return 0
    fi
  done
  pre_dir="$(make_tree "$pre")" || { emit "$id" "$R_UNK" "pre の checkout を作れない"; return 0; }
  fix_dir="$(make_tree "$fix")" || { emit "$id" "$R_UNK" "fix の checkout を作れない"; return 0; }

  for t in $tests; do
    case "$t" in
      /* | .. | ../* | */.. | */../*)
        emit "$id" "$R_UNK" "テストのパスが不正: $t"
        return 0
        ;;
    esac
    if path_has_symlink "$pre_dir" "$t"; then
      emit "$id" "$R_UNK" "テストのパスにシンボリックリンクがある: $t"
      return 0
    fi
    pdir="$(dirname "$pre_dir/$t")"
    if ! mkdir -p "$pdir" 2>/dev/null; then
      emit "$id" "$R_UNK" "テストの親を作れない: $t"
      return 0
    fi
    if ! sgit -C "$fix_dir" show "$fix:$t" >"$pre_dir/$t" 2>/dev/null; then
      emit "$id" "$R_UNK" "fix にテストが無い: $t"
      return 0
    fi
  done

  idx=0
  for t in $tests; do
    idx=$((idx + 1))
    rc=0
    (CDPATH= cd "$fix_dir" && bash "$t") >"$WORK/fix.$idx" 2>&1 </dev/null || rc=$?
    if [ "$rc" -ne 0 ]; then
      emit "$id" "$R_UNK" "fix で落ちる: $t rc=$rc"
      return 0
    fi
  done

  idx=0
  pre_failed=0
  for t in $tests; do
    idx=$((idx + 1))
    rc=0
    (CDPATH= cd "$pre_dir" && bash "$t") >"$WORK/pre.$idx" 2>&1 </dev/null || rc=$?
    if [ "$rc" -ne 0 ]; then
      pre_failed=1
    fi
  done
  if [ "$pre_failed" -eq 0 ]; then
    emit "$id" "$R_NOFIRE" "pre で全部通る"
    return 0
  fi

  if [ -z "$fires" ] || [ "$fires" = "-" ]; then
    emit "$id" "$R_UNK" "fires が無い"
    return 0
  fi
  rest="$fires"
  while [ -n "$rest" ]; do
    case "$rest" in
      *\;*)
        pair="${rest%%;*}"
        rest="${rest#*;}"
        ;;
      *)
        pair="$rest"
        rest=""
        ;;
    esac
    case "$pair" in
      *::*) ;;
      *)
        emit "$id" "$R_UNK" "fires の形が不正"
        return 0
        ;;
    esac
    fpath="${pair%%::*}"
    frag="${pair#*::}"
    if [ -z "$frag" ]; then
      emit "$id" "$R_UNK" "fires の断片が空: $fpath"
      return 0
    fi
    found_idx=""
    i=0
    for t in $tests; do
      i=$((i + 1))
      if [ "$t" = "$fpath" ]; then
        found_idx="$i"
        break
      fi
    done
    if [ -z "$found_idx" ]; then
      emit "$id" "$R_UNK" "fires のテストが tests に無い: $fpath"
      return 0
    fi
    if [ "$(frag_in_fail_lines "$WORK/pre.$found_idx" "$frag")" != "yes" ]; then
      emit "$id" "$R_UNK" "断片が FAIL の行に無い: $fpath"
      return 0
    fi
  done
  emit "$id" "$R_FIRE" "pre で落ち fix で通る"
}

run_check_in() { # dir -> 結果を出力
  local d="$1" rc=0 of="$WORK/check.out"
  (CDPATH= cd "$d" && bash -c "$check_cmd") >"$of" 2>&1 </dev/null || rc=$?
  case "$rc" in
    0) printf '%s\n' "$R_NOFIRE" ;;
    1)
      if [ "$have_expect" -eq 1 ]; then
        if grep -F -- "$expect_out" "$of" >/dev/null; then
          printf '%s\n' "$R_FIRE"
        else
          printf '%s\n' "$R_UNK"
        fi
      else
        printf '%s\n' "$R_FIRE"
      fi
      ;;
    *) printf '%s\n' "$R_UNK" ;;
  esac
}

check_side() { # commit -> 結果を出力
  local c="$1" d
  if ! commit_exists "$c"; then
    printf '%s\n' "$R_UNK"
    return 0
  fi
  d="$(make_tree "$c")" || { printf '%s\n' "$R_UNK"; return 0; }
  run_check_in "$d"
}

check_case() { # id pre fix
  local id="$1" pre="$2" fix="$3" rpre rfix
  rpre="$(check_side "$pre")"
  rfix="$(check_side "$fix")"
  printf '%s\tpre=%s\tfix=%s\n' "$id" "$rpre" "$rfix"
}

while IFS= read -r line <&3; do
  [ -n "$line" ] || continue
  id="$(field "$line" 1)"
  if [ -n "$only_case" ] && [ "$id" != "$only_case" ]; then
    continue
  fi
  pre="$(field "$line" 3)"
  fix="$(field "$line" 4)"
  if [ "$have_check" -eq 1 ]; then
    check_case "$id" "$pre" "$fix"
  else
    replay_case "$id" "$pre" "$fix" "$(field "$line" 5)" "$(field "$line" 6)"
  fi
done 3<<EOF
$rows
EOF

if [ "$have_check" -eq 1 ]; then
  printf 'current\t%s\n' "$(run_check_in "$root")"
  exit 0
fi
exit "$OVERALL"
