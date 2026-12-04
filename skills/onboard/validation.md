# Generated Files Validation

onboard完了時の健全性チェック。FAILは警告のみ（修正は強制しない）。

## チェック項目

| # | ファイル | チェック | コマンド |
|---|---------|---------|---------|
| 1 | AGENTS.md | TDD Workflow セクション | grep -q "TDD Workflow" AGENTS.md |
| 2 | AGENTS.md | Post-Approve Action | grep -q "Post-Approve Action" AGENTS.md |
| 3 | CLAUDE.md | @AGENTS.md import | head -1 CLAUDE.md \| grep -q "@AGENTS.md" |
| 4 | docs/STATUS.md | 存在 | test -f docs/STATUS.md |
| 5 | .claude/rules/ | plugin の rules/*.md と同じ内容（`local-*.md` は比べない） | `for f in "<onboard の Base directory>/../../rules/"*.md; do cmp -s "$f" ".claude/rules/${f##*/}" \|\| echo "DRIFT: ${f##*/}"; done` の出力が空 |
| 6 | CONSTITUTION.md | 存在確認 | test -f CONSTITUTION.md |
| 7 | docs/cycles/ | 命名規約 | `ls docs/cycles/*.md 2>/dev/null \| xargs -I{} basename {} \| grep -vE '^[0-9]{8}_[0-9]{4}_.+\.md$'` が空 |

## 実行方法

各項目をgrepで検証し、結果を表示:
- PASS: チェック通過
- WARN: 不足あり（修正を推奨するが強制しない）
