#!/bin/bash
# replay-tree.sh - 過去の版の checkout を作ってテストを流すスクリプトが共有する関数
#
# source して使う。使う側: scripts/eval-replay.sh、scripts/eval-agent.sh、scripts/gates/fail-before-fix.sh
#
#   replay_git_init        sgit の環境を用意する（失敗で 1）
#   sgit <args>            git の環境変数と利用者の git 設定を外して git を流す
#   replay_test_env        テストの子プロセスに渡す env の引数（REPLAY_TEST_ENV 配列）を用意する
#   replay_clone <root> <commit> <dir>
#                          root の clone --shared を dir に作り commit を detach で checkout する
#   path_has_symlink <dir> <relpath>
#                          dir から relpath をたどる途中（自身を含む）にリンクがあれば 0
#   strip_ansi <in> <out>  色の制御列を除いた写しを out に書く
#   frag_in_fail_lines <file> <fragment>
#                          先頭の語が FAIL の行に断片があれば yes、無ければ no を出す
#
# 防御の理由:
#   - git の環境変数（GIT_DIR・GIT_OBJECT_DIRECTORY など）が残ると、clone や diff が別の repo を指す
#   - 利用者の git 設定（hooks・filter・external diff）が過去の版の checkout に効くと、元の repo の外へ書く
#   - checkout の中のパスがリンクをたどって clone の外へ書き込むのを防ぐ

REPLAY_GIT_LOCAL_VARS=""
SGIT_ENV=()
REPLAY_TEST_ENV=()

replay_git_init() {
  REPLAY_GIT_LOCAL_VARS="$(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git rev-parse --local-env-vars)" \
    || return 1
  local v
  SGIT_ENV=()
  for v in $REPLAY_GIT_LOCAL_VARS; do
    SGIT_ENV+=(-u "$v")
  done
  SGIT_ENV+=(GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1)
}

sgit() {
  env "${SGIT_ENV[@]}" git "$@"
}

# テストは利用者の git 設定のまま流す（一時 repo が user.name などに頼るため）。
# git の行き先を変える環境変数だけを外す
replay_test_env() {
  local v
  REPLAY_TEST_ENV=()
  for v in $REPLAY_GIT_LOCAL_VARS; do
    REPLAY_TEST_ENV+=(-u "$v")
  done
}

replay_clone() { # root commit dir
  sgit clone --quiet --shared --no-checkout --template= "$1" "$3" >/dev/null 2>&1 </dev/null || return 1
  sgit -C "$3" -c core.hooksPath=/dev/null -c advice.detachedHead=false \
    checkout --quiet --detach "$2" >/dev/null 2>&1 </dev/null || return 1
}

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

strip_ansi() { # in out
  LC_ALL=C sed $'s/\033\\[[0-9;]*m//g' "$1" >"$2"
}

# 先頭の語が FAIL の行だけを見る（行のどこかに FAIL を含む PASS の行を数えない）。
# 断片の直後が英数字なら一致にしない（TC-R1 が TC-R16 の行に一致しないように）
frag_in_fail_lines() { # file fragment -> yes / no（file.plain に色を除いた写しを書く）
  local plain="$1.plain"
  strip_ansi "$1" "$plain"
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
