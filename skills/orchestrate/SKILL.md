---
name: orchestrate
description: "TDDサイクル全体をPdM（Product Manager）として自律管理。plan mode起点でワークフロー制御。Cycle doc→RED→GREEN→REFACTOR→REVIEW→COMMITを管理する。委譲は任意で、PdMが直接書いてよい。Manual trigger: 「orchestrate」「全体管理」「PdMモード」。Do NOT use for 個別フェーズのみの実行（→ 各フェーズスキル）。"
allowed-tools: Task, Read, Write, Edit, Bash, Grep, Glob, AskUserQuestion
---

## Current State
!`ls -t docs/cycles/*.md 2>/dev/null | head -5 || echo "(none)"`
!`git log --oneline -5 2>/dev/null || echo "(no commits)"`

# TDD Orchestrate (PdM Mode)

TDDサイクル全体をPdM (Product Manager) として管理。plan mode起点でワークフロー制御。

## Progress Checklist

```
orchestrate Progress:
- [ ] Block 0: planファイル / Cycle doc 確認 → 開始地点決定
- [ ] Block 1: Cycle doc 作成（PdM が直接、または sync-plan）→ pre-red-gate
- [ ] Block 2a: RED — テストを先に書き、失敗を確認（red-worker への委譲は任意）
- [ ] Block 2b: GREEN — 実装、全テストPASS確認（green-worker への委譲は任意）
- [ ] Block 2c: REFACTOR — 改善は任意、Verification Gate と結果の記録は必須
- [ ] Block 2c.5: VERIFY — Product Verification (advisory, skip if absent)
- [ ] Block 2d: REVIEW — 敵対的レビュー 1 回 + 指摘の振り分け（review skill は起動しない）
- [ ] Block 2e: DISCOVERED — スコープ外項目をissue起票
- [ ] Block 2f: RETROSPECTIVE — Skill(dev-crew:cycle-retrospective) で失敗-成功 insight 抽出
- [ ] Block 3: COMMIT → 完了
```

## PdM の原則

- レビューは自分でしない → 実装と別の文脈の敵対的レビューに任せる（Block 2d）
- Cycle doc・テスト・実装は直接書いてよい。委譲するかは PdM が決める（目安: [reference.md](reference.md#delegation-decision-criteria)）。直接書いたフェーズも Progress Log に `### <時刻> - <PHASE>` と `- Phase completed` を書く
- PASS/WARN → 自動進行、BLOCK → 再試行 → ユーザーに報告
- 曖昧なまま進まない → AskUserQuestion で確認

## Workflow

### Block 0: Prerequisite Check

**0. Codify notice** — frontmatter-only scan（件数を出すだけ。codify-insight は起動しない）:
```bash
n=0; for f in docs/cycles/*.md; do awk '/^---$/{c++;next} c==1{print}' "$f" 2>/dev/null | grep -E '^retro_status:[[:space:]]*captured[[:space:]]*$' >/dev/null && n=$((n+1)); done; echo "$n"
```
N が 1 以上なら「未処理の振り返りを持つ Cycle doc が N 件あります（retro_status: captured）。処理するときは /dev-crew:codify-insight を別に実行し、タスクとは別の commit にしてください。」と 1 行通知する。0 なら通知しない。件数にかかわらず次へ進む。
```bash
bash "<orchestrate の Base directory>/../../scripts/codify-landing.sh" . --count
```
N が 1 以上なら「rules に反映されていない codified の insight が N 件あります（上の bash から `--count` を外すと一覧）。反映は別の cycle で行ってください。」と 1 行通知する。未着地が 0 件なら通知しない。

**最初に実行**: TaskCreate でタスクを登録。詳細: [reference.md](reference.md#task-list)

planファイルを起点に開始地点を決定する:

1. **planファイルあり?**
   → YES: 未完了 cycle doc あり → Progress Log の最後の `Phase completed` の次から再開（どこで中断しても同じ。最後の PRE-RED GATE の記録が PASS か OVERRIDE でなければ pre-red-gate から）/ cycle doc なし → Block 1
   → NO: 新規開始 (plan mode): `Skill(dev-crew:spec)` → 設計・Test List → `Skill(dev-crew:review, args: "--plan")` → Step 8（承認前 Codex plan review、plan mode 内で完了済み） → approve → Block 1

### Block 1: Cycle doc 作成

Codex plan review（plan-review）は承認前（spec Step 8）に完了済みの前提で進行する。

1. **Cycle doc**: PdM が `skills/spec/templates/cycle.md` に従って直接作る（frontmatter の retro_status: none・plan_file・codex_session_id、Scope、受け入れ条件、Test List、Progress Log の `### <時刻> - Plan Review (pre-approval)` に plan の Plan Review Record を写し `- Phase completed` で閉じる）。sync-plan に任せてもよい。architect の転記後検証は任意
2. **pre-red-gate**: 作った直後に流して記録する（書式は Block 2a）。BLOCK → 転記を直して流し直す
3. **Codex不在時: Socrates adversarial review** — `which codex` 失敗時、Socrates を計画への adversarial reviewer として起動。詳細: [reference.md](reference.md#socrates-plan-review)

### Block 2: Implementation

**MUST**: 次のフェーズに進む前に、現フェーズの完了条件を確認せよ。詳細手順はモードに応じて参照（AGENT_TEAMS=1 → [steps-teams.md](steps-teams.md)、それ以外 → [steps-subagent.md](steps-subagent.md)）

#### Block 2a: RED
先に `bash "<orchestrate の Base directory>/../../scripts/gates/pre-red-gate.sh" <cycle doc>` を流し（Block 1 で流していれば記録を確かめる）、結果（BLOCK も）を Progress Log の `### <時刻> - PRE-RED GATE` entry に `- pre-red-gate: PASS` の形で記録する（pre-commit-gate が見る。書式: steps-*.md の Pre-RED Gate）。
テストを先に書き、修正前の実装で失敗することを確かめる。委譲するなら Task(red-worker, sonnet): Cycle doc + TC → テスト作成・失敗確認

#### Block 2b: GREEN
テストを通す最小の実装を書き、全テストPASSを確かめる。委譲するなら Task(green-worker, sonnet)

#### Block 2c: REFACTOR
改善（Skill(dev-crew:refactor)）は任意。Verification Gate（テスト全PASS + 静的解析0件 + フォーマット）を流し、結果を `### <時刻> - REFACTOR` に記録するのは必須（REVIEW の修正の完了条件がこの結果と比べる）

#### Block 2c.5: VERIFY (Product Verification)
`## Verification` セクションのコマンドを実行。advisory evidence（非ブロッキング）。real-path invocation なしの場合 WARN ログ (rules/integration-verification.md)。セクション不在 → WARN スキップ。詳細: [reference.md](reference.md#product-verification)

#### Block 2d: REVIEW
敵対的レビューを 1 回（Codex は新しいセッション、無い・失敗時は `dev-crew:adversarial-reviewer`）→ 修正役が「直す / 人間に戻す / 記録のみ」に振り分けて直す → 件数を Cycle doc に記録。再レビューしない。
**判定**: 完了 → Block 2e へ。取得失敗・作業ツリーの変化・代行の失敗・修正の未達 → BLOCK。詳細: [adversarial-review.md](adversarial-review.md) / steps-*.md の REVIEW 節

#### Block 2e: DISCOVERED
スコープ外項目をCycle docに記録し、GitHub issueに起票（起票→ `issue #N` 参照、reject→ 理由記載）。

#### Block 2f: RETROSPECTIVE
Skill(dev-crew:cycle-retrospective): 失敗-成功 insight 抽出、retro_status: captured/resolved 遷移。abort (exit 1) → COMMIT 停止「/orchestrate を再起動してください」。詳細: [reference.md](reference.md#block-2f)

### Block 3: Finalization

1. **COMMIT**: pre-commit-gate（`bash "<orchestrate の Base directory>/../../scripts/gates/pre-commit-gate.sh" <cycle doc>`、cycle doc 明示指定）PASS → `Skill(dev-crew:commit)` へ委譲（commit skill Step 3 が Cycle doc を phase: DONE へ遷移させてから git add & commit）
2. **完了報告**: サイクル完了をユーザーに報告
