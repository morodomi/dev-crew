#!/bin/bash
# decision-ledger.sh - 人間の判断点（AskUserQuestion）の件数を、消える前に repo の外の台帳へ残す
#
# Usage:
#   decision-ledger.sh record  [--projects-dir DIR] [--ledger FILE]
#   decision-ledger.sh summary [--ledger FILE]
#
# 手で流す（hook・cron には組み込まない）。session の記録（~/.claude/projects）は 30 日ほどで
# 消えるので、30 日より短い間隔で record を流す。台帳は件数だけで、質問文・選択肢・答えは書かない。
# 既定の台帳: ${XDG_DATA_HOME:-$HOME/.local/share}/dev-crew/decision-ledger.tsv
# 本体は decision-ledger.py。JSONL の読み取りと台帳の upsert を Python で行う。

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: python3 is required" >&2
  exit 2
fi
exec python3 "$(CDPATH= cd "$(dirname "$0")" && pwd)/decision-ledger.py" "$@"
