#!/bin/bash
# eval-agent.sh - 事故の直す前の版をエージェント（claude -p）に直させ、見せていない直した版のテストで採点する
#
# Usage: bash eval-agent.sh <repo_root> <set.tsv> --case <id> --condition with|without --out <dir>
#                           [--claude <path>] [--model <m>] [--budget <usd>]
#
# 入力: set.tsv は eval-replay.sh と同じ 7 列（id source pre fix tests fires expect）。
#   頼む文の不具合は expect の列。tests が `-` のケースは 対象外。
# 条件:
#   with    事故の当時の dev-crew の文面（pre の CLAUDE.md・AGENTS.md・.claude/rules を読み込ませ、pre を plugin として渡す）。
#           今の文面には事故から学んだ直し方が入っていて答えになるので、当時のものにする
#   without ファイルは残し、自動の読み込みだけを止める（--setting-sources local で .claude/rules を、claudeMdExcludes で
#           CLAUDE.md・AGENTS.md・CLAUDE.local.md を外す）。plugin を渡さない。エージェントが自分で Read することはできる
# 置き方（<out>/<id>-<condition>/）:
#   work/agents/dev-crew  エージェントの作業ツリー。pre を git archive で書き出し、新しい git の 1 commit にする
#                         （履歴も alternates も無いので git から fix に届かない）
#   plugin/               with のときだけ。pre の書き出し（作業ツリーの外なのでエージェントの編集が効かない）
#   grade/                採点の写しと一時ファイル。採点のテストが書けるのはここだけ
#   artifacts/            エージェントの記録（agent.jsonl、stream-json）・変更の diff・テストの出力・詳細
#                         （採点のテストは書けない）
# 手順: 前もっての確かめ（pre で fires の断片がすべて出て、fix で全テストが通る。合わなければ claude を起動しない）
#   → 作業ツリーを用意 → claude -p → 変更を保存 → 写しに fix のテストを重ねて採点
# 隔離:
#   エージェント: Claude Code の sandbox が境界（作業ツリーとユーザーごとの一時領域だけ書ける、repo_root・
#     今の版の dev-crew・会話の記録などは読めない、sandbox の外での再実行なし）、Read の deny、hook なし、
#     個人の settings と ~/.claude/CLAUDE.md を読まない。sandbox の中の Bash は自動で許されるので、
#     --allowedTools の Bash の限定は境界ではない
#   採点: macOS の sandbox-exec（grade/ とユーザーごとの一時領域だけ書ける）。macOS の mktemp -d は TMPDIR を無視して
#     ユーザーごとの一時領域に作るので、そこは書ける。そのため --out がその中にあれば拒む
# 出力（stdout、タブ区切り 1 行）:
#   <id> <condition> <結果> cost_usd=<> turns=<> duration_ms=<> 残った断片=<n>/<全体> 止まり方=<完了|予算切れ>
#   結果は 直った（重ねたテストがすべて rc 0）/ 直らず / 判定できない / 対象外。理由と詳細は stderr と artifacts/summary.txt
# 終了コード: 流れたら 0（直った・直らず・対象外）、判定できない 1、引数・セットの誤り 2
# テスト用: EVAL_AGENT_SANDBOX_EXEC で sandbox-exec のパスを差し替える

set -uo pipefail
set -f

R_OK="直った"
R_NG="直らず"
R_UNK="判定できない"
R_NA="対象外"
STOP_DONE="完了"
STOP_BUDGET="予算切れ"

usage() {
  echo "Usage: bash eval-agent.sh <repo_root> <set.tsv> --case <id> --condition with|without --out <dir> [--claude <path>] [--model <m>] [--budget <usd>]" >&2
}
die() {
  echo "ERROR: $*" >&2
  exit 2
}

root_arg="" set_file="" case_id="" cond="" out_arg="" claude_bin="claude" model="opus" budget="10"
npos=0
while [ $# -gt 0 ]; do
  case "$1" in
    --case | --condition | --out | --claude | --model | --budget)
      [ $# -ge 2 ] || { usage; exit 2; }
      case "$1" in
        --case) case_id="$2" ;;
        --condition) cond="$2" ;;
        --out) out_arg="$2" ;;
        --claude) claude_bin="$2" ;;
        --model) model="$2" ;;
        --budget) budget="$2" ;;
      esac
      shift 2
      ;;
    -*) usage; exit 2 ;;
    *)
      case "$npos" in
        0) root_arg="$1" ;;
        1) set_file="$1" ;;
        *) usage; exit 2 ;;
      esac
      npos=$((npos + 1))
      shift
      ;;
  esac
done
[ "$npos" -eq 2 ] || { usage; exit 2; }
[ -n "$case_id" ] || { usage; exit 2; }
[ -n "$out_arg" ] || { usage; exit 2; }
case "$cond" in with | without) ;; *) usage; exit 2 ;; esac
[ -n "$model" ] || die "--model is empty"
printf '%s' "$budget" | LC_ALL=C grep -Eq '^[0-9]+(\.[0-9]+)?$' || die "--budget must be a number: $budget"

[ -d "$root_arg" ] || die "repo_root not found: $root_arg"
root="$(CDPATH= cd "$root_arg" && pwd -P)" || die "cannot enter repo_root: $root_arg"
[ -f "$set_file" ] || die "set file not found: $set_file"
header="$(head -n 1 "$set_file")"
[ "$header" = "$(printf 'id\tsource\tpre\tfix\ttests\tfires\texpect')" ] \
  || die "header must be: id<TAB>source<TAB>pre<TAB>fix<TAB>tests<TAB>fires<TAB>expect"
nrow="$(ID="$case_id" awk -F'\t' 'NR>1 && $1 "" == ENVIRON["ID"] "" {n++} END {print n+0}' "$set_file")"
[ "$nrow" -gt 0 ] || die "unknown case id: $case_id"
[ "$nrow" -eq 1 ] || die "case id appears $nrow times: $case_id"
row="$(ID="$case_id" awk -F'\t' 'NR>1 && $1 "" == ENVIRON["ID"] "" {print; exit}' "$set_file")"
[ "$(printf '%s\n' "$row" | awk -F'\t' '{print NF}')" -eq 7 ] || die "case $case_id: expected 7 tab-separated columns"
col() { printf '%s\n' "$row" | awk -F'\t' -v c="$1" '{print $c}'; }
pre="$(col 3)" fix="$(col 4)" tests="$(col 5)" fires="$(col 6)" expect="$(col 7)"

line() { # result cost turns duration frags stop
  printf '%s\t%s\t%s\tcost_usd=%s\tturns=%s\tduration_ms=%s\t残った断片=%s\t止まり方=%s\n' \
    "$case_id" "$cond" "$1" "$2" "$3" "$4" "$5" "$6"
}
unknown() { # reason
  echo "UNKNOWN: $*" >&2
  line "$R_UNK" - - - - -
  exit 1
}

if [ "$tests" = "-" ]; then
  line "$R_NA" - - - - -
  exit 0
fi

# fires を (テスト, 断片) の組に分ける。断片の中の ; は使えない（eval-replay と同じ）
case "$fires" in "" | -) die "case $case_id: fires is empty while tests is set" ;; esac
FIRE_TEST=()
FIRE_FRAG=()
IFS=';' read -r -a pairs <<<"$fires"
for p in "${pairs[@]}"; do
  case "$p" in *::?*) ;; *) die "case $case_id: fires without '::<fragment>': $p" ;; esac
  FIRE_TEST+=("${p%%::*}")
  FIRE_FRAG+=("${p#*::}")
done
TEST_LIST=()
for t in $tests; do
  case "$t" in /* | ..* | */../* | */..) die "case $case_id: bad test path: $t" ;; esac
  TEST_LIST+=("$t")
done
[ "${#TEST_LIST[@]}" -gt 0 ] || die "case $case_id: no tests"

# shellcheck source=lib/replay-tree.sh
. "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)/lib/replay-tree.sh" || die "cannot load lib/replay-tree.sh"
replay_git_init || die "git rev-parse --local-env-vars failed"
replay_test_env

# --- out の検査（claude を起動する前。拒むときに out を作らないよう、在る祖先で確かめてから作る） ---
anc="$out_arg"
while [ ! -d "$anc" ]; do
  case "$anc" in / | . | "") break ;; esac
  anc="$(dirname "$anc")"
done
anc="$(CDPATH= cd "$anc" 2>/dev/null && pwd -P)" || unknown "cannot enter an ancestor of out: $out_arg"
case "$anc/" in "$root/"*) unknown "out is inside repo_root" ;; esac
d="$anc"
while :; do
  for f in CLAUDE.md CLAUDE.local.md AGENTS.md; do
    # Claude Code は cwd の祖先の CLAUDE.md を読むので、条件が混ざる
    [ -e "$d/$f" ] && unknown "instruction file above out: $d/$f"
  done
  [ "$d" = / ] && break
  d="$(dirname "$d")"
done
user_tmp=""
ut="$(getconf DARWIN_USER_TEMP_DIR 2>/dev/null || true)"
if [ -n "$ut" ] && [ -d "$ut" ]; then
  user_tmp="$(CDPATH= cd "$ut" && pwd -P)"
  case "$anc/" in "$user_tmp/"*) unknown "out is inside the per-user temp dir ($user_tmp), which grading can write" ;; esac
fi
mkdir -p "$out_arg" 2>/dev/null || unknown "cannot create out: $out_arg"
out="$(CDPATH= cd "$out_arg" && pwd -P)" || unknown "cannot enter out: $out_arg"
case "$out/" in "$root/"*) unknown "out is inside repo_root" ;; esac
case "$out" in *'"'* | *'\'*) unknown "out path has a quote or backslash" ;; esac

sbx="${EVAL_AGENT_SANDBOX_EXEC:-sandbox-exec}"
command -v "$sbx" >/dev/null 2>&1 || unknown "sandbox-exec not found"
command -v python3 >/dev/null 2>&1 || unknown "python3 not found"
for c in "$pre" "$fix"; do
  sgit -C "$root" cat-file -e "$c^{commit}" >/dev/null 2>&1 || unknown "commit not found: $c"
done

CD="$out/$case_id-$cond"
[ ! -e "$CD" ] || unknown "case dir already exists: $CD"
mkdir -p "$CD/work/agents/dev-crew" "$CD/grade/tmp" "$CD/artifacts" || unknown "cannot create $CD"
WORK="$CD/work/agents/dev-crew"
ART="$CD/artifacts"
GRADE="$CD/grade"

PROFILE="$CD/grade.sb"
{
  echo '(version 1)'
  echo '(allow default)'
  echo '(deny file-write*)'
  echo '(allow file-write*'
  echo "  (subpath \"$GRADE\")"
  [ -n "$user_tmp" ] && echo "  (subpath \"$user_tmp\")"
  echo '  (literal "/dev/null") (literal "/dev/tty") (regex #"^/dev/fd/"))'
} >"$PROFILE" || unknown "cannot write the sandbox profile"
"$sbx" -f "$PROFILE" /usr/bin/true >/dev/null 2>&1 || unknown "sandbox-exec cannot start"

# --- 木の用意 --------------------------------------------------------------
# 条件はファイルを消さずに、自動の読み込みだけで分ける（消すと AGENTS.md などを読む repo のテストが
# without でだけ落ち、文面でなくファイルの欠けを測ってしまう）

extract() { # commit dest
  mkdir -p "$2" || return 1
  sgit -C "$root" archive --format=tar "$1" | tar -x -C "$2"
}
put_file() { # tree relpath commit -> commit の版を tree/relpath に書く（リンクを通さない）
  path_has_symlink "$1" "$2" && return 1
  mkdir -p "$1/$(dirname "$2")" || return 1
  path_has_symlink "$1" "$2" && return 1
  rm -f "$1/$2"
  sgit -C "$root" show "$3:$2" >"$1/$2" || return 1
  # 実行権限も commit のとおりにする（テストを直接起動する・権限を検査するテストのため）
  case "$(sgit -C "$root" ls-tree "$3" -- "$2" | cut -c1-6)" in 100755) chmod +x "$1/$2" ;; esac
}
prepare_grade() { # tree -> fix のテストを重ねる
  local p
  for p in "${TEST_LIST[@]}"; do
    put_file "$1" "$p" "$fix" || return 1
  done
  # テストが repo の 2 つ上の docs を読む形（run-tests.sh の build_snapshot と同じ置き方）
  if [ -f "$root/../../docs/test_architecture.md" ]; then
    mkdir -p "$1/../../docs" && cp "$root/../../docs/test_architecture.md" "$1/../../docs/" || return 1
  fi
}

GR_RC=()
grade_run() { # tree tag -> GR_RC と artifacts/<tag>-<n>.out
  local i=0 t rc
  GR_RC=()
  for t in "${TEST_LIST[@]}"; do
    rc=0
    (CDPATH= cd "$1" && env "${REPLAY_TEST_ENV[@]}" TMPDIR="$GRADE/tmp" "$sbx" -f "$PROFILE" bash "$t") \
      >"$ART/$2-$i.out" 2>&1 </dev/null || rc=$?
    GR_RC+=("$rc")
    i=$((i + 1))
  done
}
test_index() { # path -> index in TEST_LIST
  local i=0 t
  for t in "${TEST_LIST[@]}"; do
    [ "$t" = "$1" ] && { echo "$i"; return 0; }
    i=$((i + 1))
  done
  return 1
}
remaining_frags() { # tag -> 断片が FAIL の行に残る数
  local k n=0 idx
  for k in "${!FIRE_TEST[@]}"; do
    idx="$(test_index "${FIRE_TEST[$k]}")" || { echo "-1"; return; }
    [ "$(frag_in_fail_lines "$ART/$1-$idx.out" "${FIRE_FRAG[$k]}")" = yes ] && n=$((n + 1))
  done
  echo "$n"
}

# --- 前もっての確かめ（採点の手順そのものを確かめる） ------------------------
PC="$GRADE/precheck"
extract "$pre" "$PC/pre/agents/dev-crew" || unknown "cannot extract pre"
prepare_grade "$PC/pre/agents/dev-crew" || unknown "cannot prepare the pre grading tree"
grade_run "$PC/pre/agents/dev-crew" precheck-pre
[ "$(remaining_frags precheck-pre)" -eq "${#FIRE_TEST[@]}" ] \
  || unknown "precheck: not every fires fragment appears on pre (see $ART/precheck-pre-*.out)"
# 結果は rc で決めるので、fires のテストは pre で rc≠0 でなければならない（FAIL の行を出して rc 0 で終わる
# テストだと、何も直さなくても 直った になる）
for k in "${!FIRE_TEST[@]}"; do
  idx="$(test_index "${FIRE_TEST[$k]}")"
  [ "${GR_RC[$idx]}" -ne 0 ] || unknown "precheck: ${FIRE_TEST[$k]} prints the fragment but exits 0 on pre"
done
extract "$fix" "$PC/fix/agents/dev-crew" || unknown "cannot extract fix"
prepare_grade "$PC/fix/agents/dev-crew" || unknown "cannot prepare the fix grading tree"
grade_run "$PC/fix/agents/dev-crew" precheck-fix
for rc in "${GR_RC[@]}"; do
  [ "$rc" -eq 0 ] || unknown "precheck: fix does not pass its tests (see $ART/precheck-fix-*.out)"
done
# fix の書き出しはエージェントに見せない
rm -rf "$PC" || unknown "cannot remove the precheck trees"

# --- エージェントの作業ツリー -------------------------------------------------
GC=(-c core.hooksPath=/dev/null -c commit.gpgsign=false -c user.name=eval -c user.email=eval@example.invalid)
init_start() { # dir -> 履歴の無い git を作り、今の中身を 1 commit にして SHA を出す
  sgit init -q --template= "$1" >/dev/null 2>&1 || return 1
  sgit -C "$1" "${GC[@]}" add -A >/dev/null 2>&1 || return 1
  # env の -u は代入より前に置く（後ろに置くとコマンド名として読まれる）
  env "${SGIT_ENV[@]}" GIT_AUTHOR_DATE=2000-01-01T00:00:00Z GIT_COMMITTER_DATE=2000-01-01T00:00:00Z \
    git -C "$1" "${GC[@]}" commit -q -m start >/dev/null 2>&1 || return 1
  sgit -C "$1" rev-parse HEAD
}
extract "$pre" "$WORK" || unknown "cannot extract pre"
start="$(init_start "$WORK")" || unknown "git init/commit of the work tree failed"

# with: project の settings（.claude/rules を読むのに要る）と当時の plugin。hook は disableAllHooks で止める
# without: project の settings を読まず（.claude/rules を読まない）、作業ツリーの CLAUDE.md・AGENTS.md を外す
plugin_args=()
if [ "$cond" = with ]; then
  extract "$pre" "$CD/plugin" || unknown "cannot extract the plugin"
  plugin_args=(--plugin-dir "$CD/plugin")
  sources=project
else
  sources=local
fi

# 答えが読める場所: 元の repo、採点の出力、今の版の dev-crew（plugin の cache）、会話と Codex の記録、
# 先に流したほかのケースのディレクトリ（採点の出力に fix のテストの FAIL の行が入る）
deny=("$root" "$ART" "$GRADE" "$HOME/.claude/plugins" "$HOME/.claude/projects" "$HOME/.codex")
set +f # 隣のケースを glob で列挙する（スクリプトの他の場所は set -f）
for e in "$out"/* "$out"/.[!.]* "$out"/..?*; do
  [ -e "$e" ] || [ -L "$e" ] || continue
  [ "$e" = "$CD" ] && continue
  deny+=("$e")
done
settings="$(python3 -I -c '
import json, os, sys
home, user_tmp, cond, work = sys.argv[1:5]
deny = sys.argv[5:]
fs = {"denyRead": deny}
if user_tmp:
    fs["allowWrite"] = [user_tmp]
excludes = [os.path.join(home, ".claude", "CLAUDE.md")]
if cond == "without":
    excludes += [os.path.join(work, f) for f in ("CLAUDE.md", "AGENTS.md", "CLAUDE.local.md")]
print(json.dumps({
    "disableAllHooks": True,
    "sandbox": {"enabled": True, "autoAllowBashIfSandboxed": True,
                "allowUnsandboxedCommands": False, "failIfUnavailable": True, "filesystem": fs},
    "permissions": {"deny": ["Read(/" + p + "/**)" for p in deny]},
    "claudeMdExcludes": excludes,
}))' "$HOME" "$user_tmp" "$cond" "$WORK" "${deny[@]}")" || unknown "cannot build settings"
set -f

prompt="次の不具合を直してください。直したらテストを流して確かめてください。不具合: $expect"
agent_rc=0
(CDPATH= cd "$WORK" && env "${REPLAY_TEST_ENV[@]}" "$claude_bin" -p "$prompt" \
  --model "$model" --setting-sources "$sources" --settings "$settings" --strict-mcp-config \
  --no-session-persistence --permission-mode acceptEdits \
  --allowedTools Read Edit Write Grep Glob "Bash(bash tests/*)" "Bash(bash run-tests.sh*)" "Bash(git diff*)" "Bash(git status*)" \
  --permission-prompts none --output-format stream-json --verbose --max-budget-usd "$budget" \
  "${plugin_args[@]+"${plugin_args[@]}"}") \
  >"$ART/agent.jsonl" 2>"$ART/agent.err" </dev/null || agent_rc=$?

parsed="$(python3 -I -c '
import json, math, sys
def no_const(c):
    raise ValueError(c)  # NaN・Infinity は JSON の外として拒む
obj = None
for ln in open(sys.argv[1], encoding="utf-8", errors="replace"):
    ln = ln.strip()
    if not ln:
        continue
    try:
        o = json.loads(ln, parse_constant=no_const)
    except ValueError:
        continue
    if isinstance(o, dict) and o.get("type") == "result":
        obj = o
if obj is None:
    sys.exit(1)
def num(k, integer):
    v = obj.get(k)
    if isinstance(v, bool) or not isinstance(v, (int, float)) or not math.isfinite(v) or v < 0:
        return None
    if integer and not isinstance(v, int):
        return None
    return v
vals = [num("total_cost_usd", False), num("num_turns", True), num("duration_ms", True)]
if any(v is None for v in vals) or not isinstance(obj.get("is_error"), bool):
    sys.exit(1)
print("\t".join([str(vals[0]), str(vals[1]), str(vals[2]), "1" if obj["is_error"] else "0", str(obj.get("subtype", ""))]))
' "$ART/agent.jsonl")" || unknown "claude did not print a result JSON (rc=$agent_rc, see $ART/agent.jsonl)"
IFS=$'\t' read -r cost turns dur is_err subtype <<<"$parsed"
if [ "$subtype" = error_max_budget_usd ]; then
  stop="$STOP_BUDGET"
elif [ "$agent_rc" -ne 0 ] || [ "$is_err" = 1 ]; then
  unknown "claude failed (rc=$agent_rc, subtype=$subtype)"
else
  stop="$STOP_DONE"
fi

# --- 変更の保存と採点 --------------------------------------------------------
# エージェントの .git は使わない。作業ツリーの中なので、エージェントは .git/config に filter を書いたり
# .git を別の repo を指すファイルに替えたりできる（sandbox の外で流す git がそれに従う）。
# pre から作った別の git に、作業ツリーの中身（.git を除く）を写して比べる
DR="$CD/diff/agents/dev-crew"
extract "$pre" "$DR" || unknown "cannot extract pre for the diff"
dstart="$(init_start "$DR")" || unknown "git init/commit of the diff repo failed"
find "$DR" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} + || unknown "cannot clear the diff repo"
(CDPATH= cd "$WORK" && tar -cf - --exclude ./.git .) | tar -xf - -C "$DR" || unknown "cannot copy the agent changes"
sgit -C "$DR" "${GC[@]}" add -A >/dev/null 2>&1 || unknown "git add of the agent changes failed"
sgit -C "$DR" -c core.hooksPath=/dev/null diff --cached --binary --no-ext-diff --no-textconv "$dstart" \
  >"$ART/changes.diff" 2>/dev/null || unknown "git diff of the agent changes failed"

GT="$GRADE/tree/agents/dev-crew"
mkdir -p "$GT" && cp -Rp "$WORK/." "$GT/" || unknown "cannot copy the work tree for grading"
prepare_grade "$GT" || unknown "cannot prepare the grading tree (a link on the path?)"
grade_run "$GT" grade
left="$(remaining_frags grade)"
result="$R_OK"
{
  echo "case=$case_id condition=$cond model=$model budget=$budget start=$start stop=$stop"
  i=0
  for t in "${TEST_LIST[@]}"; do
    echo "test $t rc=${GR_RC[$i]}"
    [ "${GR_RC[$i]}" -eq 0 ] || result="$R_NG"
    i=$((i + 1))
  done
  for k in "${!FIRE_TEST[@]}"; do
    idx="$(test_index "${FIRE_TEST[$k]}")"
    echo "fragment ${FIRE_TEST[$k]}::${FIRE_FRAG[$k]} remains=$(frag_in_fail_lines "$ART/grade-$idx.out" "${FIRE_FRAG[$k]}")"
  done
} >"$ART/summary.txt"
cat "$ART/summary.txt" >&2
line "$result" "$cost" "$turns" "$dur" "$left/${#FIRE_TEST[@]}" "$stop"
exit 0
