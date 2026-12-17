---
paths:
  - "docs/cycles/**"
---
# Agent Prompts — 記録の時刻と、gate が読む形

Cycle doc の記録（Progress Log の見出し・frontmatter の updated）と、gate が読む形についての決まり。委譲するときも PdM が直接書くときも同じ。

## 推奨

- 委譲 prompt の「完了時の義務」に、フェーズ記録（Progress Log 見出し・frontmatter updated）の timestamp を date "+%Y-%m-%d %H:%M" の実測値で記録する契約を明記する。LLM は実測なしでは「もっともらしい時刻」を推定生成する。updated は gate の選択キーであり逆行・未来値は決定性を汚染する (cycle 20260706_1216 #3)
- 委譲 prompt テンプレートに、委譲 worker のフェーズ完了マーカー（`<PHASE> ... Phase completed`）を gate が読める形で Progress Log に記録する義務を必須項目化する。当時は sync-plan 相当を代行する場合の SYNC-PLAN 完了マーカー欠落が pre-red-gate を BLOCK し得た（2 回再発 → 2-strike で自動契約化） (docs/cycles/20260717_1126_approval-reorder.md #4)。2026-12-09 に pre-red-gate は SYNC-PLAN の完了記録を求めなくなった（sync-plan は任意。docs/cycles/20261209_1110_r2a1-gate-no-sync-plan.md）。ほかのフェーズの完了マーカーは散文のまま
- timestamp 契約（cycle 20260706_1216 #3）を「委譲 prompt」から「Progress Log 追記全般（orchestrator 自身の追記を含む）」へ拡張する。timestamp は `date "+%Y-%m-%d %H:%M"` で実測し、その値を Edit で書く（推定した時刻を書かない） (docs/cycles/20260721_1503_rules-load-trigger-reclassification.md #2)
- gate が読む形（完了マーカーなど）は rule の散文でなく、書く役の定義（agent / テンプレート）に置き、その定義の文面を gate に通すテストで固定する。散文の「自動契約化」は再発した (20261027_1750 #1)
- timestamp 契約の対象は worker への依頼に限らず、PdM が委譲 prompt や plan に埋め込む値（cycle id、Plan Review Record の時刻）も含む。値を書く直前に `date` を取る (20261020_0955 #2)

## 出典

- cycle 20260706_1216 #3 — 委譲 worker のフェーズ記録 timestamp は date 実測必須
- `docs/cycles/20260717_1126_approval-reorder.md #4` — 委譲 worker のフェーズ完了マーカーを必須項目化（2-strike）
- `docs/cycles/20260721_1503_rules-load-trigger-reclassification.md #2` — timestamp 契約を Progress Log 追記全般へ拡張
