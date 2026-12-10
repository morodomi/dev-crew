---
feature: r2a2b-entry-docs-optional-delegation
cycle: 20261210_1047
phase: DONE
complexity: standard
test_count: 5
risk_level: medium
retro_status: captured
codex_session_id: "01a25d87-fd07-78a1-af1d-9c65b6f8f600"
plan_file: /Users/morodomi/.claude/plans/20261210_r2a2b-entry-docs.md
created: 2026-12-10 10:47
updated: 2026-12-10 13:03
---

# R2a-2b: 入口の文書とテンプレートを「委譲は任意」にそろえる

#320（R2）の R2a の最後の段。この doc は PdM が `skills/spec/templates/cycle.md` に従って直接作った。計画の全文は plan_file（承認した plan を cycle 専用のパスに写したもの。T-5）。

## Scope Definition

### In Scope
- AGENTS.md, CLAUDE.md, README.md, .claude/rules/post-approve.md
- rules/doc-mutations.md, .claude/rules/doc-mutations.md
- docs/workflow.md, docs/architecture.md, docs/skill-map.md
- skills/spec/SKILL.md, skills/spec/reference.md, skills/spec/reference.ja.md
- skills/onboard/reference.md, skills/red/SKILL.md
- agents/sync-plan.md, agents/architect.md
- CHANGELOG.md, docs/STATUS.md, docs/NEXT.md、この doc

### Out of Scope
- Morodomi の上位の CLAUDE.md（dev-crew の外）
- 導入先で既に生成済みのファイル（R4、#247）
- agent 定義の削除、orchestrate 本体（R2a-2a で済み）
- docs/project-conventions/、docs/v3-*.md、docs/research/
- R2b

### Files to Change (target: 10 or less)
20 件。目安を超えるが、ユーザーの決定（2026-12-10）で 1 つの cycle にまとめた（文面だけの変更で、分けると文書どうしが食い違う期間ができる）

## Environment

### Scope
- Layer: Backend（文書とテンプレート）
- Plugin: なし（dev-crew 本体）
- Risk: 35 (WARN)

### Runtime
- bash 3.2.57

### Dependencies (key packages)
- なし

## Context & Dependencies

### Reference Documents
- docs/research/harness-rethink-2026-12.md
- docs/cycles/20261209_1110_r2a1-gate-no-sync-plan.md（R2a-1）
- docs/cycles/20261209_1340_r2a2a-orchestrate-optional-delegation.md（R2a-2a）

### Related Issues/PRs
- #320、PR #321、PR #322

## Recall

- docs/cycles/20260717_1126_approval-reorder.md: 順序の変更は旧記述の除去と新記述の対で完了させる。AC-1 の grep が旧記述の不在を確かめる
- docs/cycles/20260716_1328_doc-drift-fix.md: 0 件の型が新しい文面に当たらないことを先に測る（T-4）

## 受け入れ条件

- AC-1: 入口の文書とテンプレートに、委譲を義務にする文面と、sync-plan → architect を必須の流れとする文面が無い（AC-1 の grep が 0 件）
- AC-2: 流れの 1 行が AGENTS.md と onboard のテンプレートで同じで、既存のテストが（変えずに）すべて通る
- AC-3: onboard のテンプレートの AI Behavior Principles と Post-Approve Action、spec の plan テンプレートが「委譲は任意、直接書いてよい、レビューは別の文脈」を書き、onboard の初期チェックと更新チェックの両方が旧い Workflow 行を見分けて上書きを提案する（人が確認）
- AC-4: docs/workflow.md の pre-red-gate の説明が、pre-red-gate.sh の今の検査と食い違わない
- AC-5: この doc の frontmatter が検査を通り、pre-red-gate と pre-commit-gate を通る

## Test List

### TODO

### WIP

### DISCOVERED
- sync-plan の転記様式に override が無い → issue #323

### DONE
- [x] T-3: Given 書き換える前の文書, When AC-1 の grep, Then 1 件以上（対照）
- [x] T-4: Given AC-1 の grep の型, When 新しい文面の候補に当てる, Then 0 件
- [x] T-5: Given 承認した plan と cycle 専用のパスに写した plan, When cmp と plan-hash.sh, Then 全体が同一で hash も一致
- [x] T-1: Given 書き換えた文書, When full suite, Then 既存のテストがすべて通る（テストは変えない）
- [x] T-2: Given 書き換えた文書, When AC-1 の grep, Then 0 件

## Implementation Notes

### Goal
入口の文書と導入先に配るテンプレートの文面を「委譲は任意。PdM が Cycle doc・テスト・実装を直接書いてよい。sync-plan と architect は任意。REVIEW は実装と別の文脈の敵対的レビュー」にそろえる。

### Background
R2a-1 で gate は sync-plan の実行を求めなくなり、R2a-2a で orchestrate の委譲を任意にした。入口の文書とテンプレートには委譲の義務と sync-plan → architect の固定の流れが残っている。

### Design Approach
計画（plan_file）の「変える中身」1〜12。既存のテストが固定している文言は意味を変えても残し、テストは変えない。

## Verification

```bash
bash run-tests.sh
bash <scratchpad>/ac1.sh   # AC-1 の grep（計画の AC-1 と同じ型と 16 ファイル）。0 件で rc=1
wc -l skills/spec/SKILL.md
bash scripts/validate-cycle-frontmatter.sh docs/cycles/20261210_1047_r2a2b-entry-docs-optional-delegation.md
bash scripts/gates/pre-red-gate.sh docs/cycles/20261210_1047_r2a2b-entry-docs-optional-delegation.md
bash scripts/gates/pre-commit-gate.sh docs/cycles/20261210_1047_r2a2b-entry-docs-optional-delegation.md   # COMMIT の前
```

real-path: この cycle を、R2a-2a で書き換えた `/dev-crew:orchestrate`（新しい本文）を起動して進める。Block 1 で PdM が Cycle doc を作り、委譲せずに直す。

## Progress Log

### 2026-12-10 10:47 - KICKOFF
- 計画の承認の後、PdM がテンプレートに従ってこの doc を作った。sync-plan と architect は使っていない
- `/dev-crew:orchestrate` を起動し、R2a-2a で書き換えた本文（Block 1 が「Cycle doc 作成（PdM が直接、または sync-plan）」）が読み込まれたことを確かめた（real-path）
- T-5: 承認した plan を `/Users/morodomi/.claude/plans/20261210_r2a2b-entry-docs.md` に写した。cmp で全体が同一、plan-hash.sh の hash は両方 5f7432ea1d3e0f974ef5a38bdfd11e6f72111b297960f0ae049526d2fd0d73a5
- T-3: 書き換える前の 16 ファイルで AC-1 の grep は 20 件（空振りしていない対照）
- T-4: 新しい文面の候補 8 行に AC-1 の型を当てて 0 件（rc=1）
- Phase completed

### 2026-12-10 10:47 - Plan Review (pre-approval)
- codex_session_id: 01a25d87-fd07-78a1-af1d-9c65b6f8f600
- review_attempts:
  - {started: 10:18, completed: 10:21, verdict: BLOCK}
  - {started: 10:22, completed: 10:23, verdict: BLOCK}
- findings 要約: attempt 1（BLOCK）: onboard の移行案内が AC-1 の型に当たる、rules/doc-mutations と mirror・red skill・architect :87 の漏れ、pre-red-gate が確かめる範囲の書き方、onboard の初期チェックが旧版を見分けない、plan のパスが前の cycle と重なる。5 件とも反映。attempt 2（BLOCK、最終の 1 回）: architect :71・:79 が AC-1 に当たる、onboard の更新チェックの見出しが TC-05 の順に合わない、spec reference の hash の照合と skill-map の旧手順、T-5 に cmp。4 件ともレビュー後の変更として反映した（再レビューはしていない）
- unresolved_blocks: なし（attempt 2 の 4 件はレビュー後の変更として反映。再レビューはしていない）
- plan_presented: 2026-12-10 10:26
- reviewed_plan_hash: 5f7432ea1d3e0f974ef5a38bdfd11e6f72111b297960f0ae049526d2fd0d73a5
- override: 2026-12-10 10:25 の AskUserQuestion で、ユーザーが「認める」を選んだ。attempt 2 の 4 件をレビュー後の変更として認め、BLOCK を override して承認に進む
- verdict: BLOCK-overridden
- Phase completed

### 2026-12-10 10:48 - PRE-RED GATE
- pre-red-gate: PASS（PdM が作った doc。作った直後に流した。validate-cycle-frontmatter も rc=0）

### 2026-12-10 10:53 - RED
- 文書の変更のため、新しいテストは作らない（計画の Test List）。RED は T-3 の対照（書き換える前に AC-1 の grep が 20 件）と T-4（新しい文面の候補に 0 件）で代えた
- Phase completed

### 2026-12-10 10:53 - GREEN
- PdM が委譲せずに 16 ファイルを書き換えた（計画の「変える中身」1〜11b）。テストは 1 本も変えていない
- 固定されている文言は意味を変えて残した: 「プロンプトベースの規律」、spec reference の `- sync-plan`・`- architect` の行頭と「設計レビュー」、post-approve.md の `Skill(dev-crew:sync-plan)`・「禁止」・「承認前」・「3 分岐」、architect.md の `Task(dev-crew:sync-plan)`・3 分岐の語、sync-plan.md の「直接呼び出し不可」、onboard の「sync-plan 固定表記の更新チェック」、workflow.md の図の sync-plan（plan-review より後）
- pre-red-gate の説明（docs/workflow.md・docs/skill-map.md・skills/red/SKILL.md・post-approve.md）は pre-red-gate.sh の BLOCK 条件（`grep -n 'BLOCK:'` で一覧）と突き合わせて書いた
- T-2: AC-1 の grep 0 件（rc=1）。AC-4 の grep 0 件。skills/spec/SKILL.md は 99 行のまま
- T-1: full suite PASS 126 / FAIL 0
- Phase completed

### 2026-12-10 10:56 - REFACTOR
- 改善（refactor skill）は省いた（文書の変更）。CHANGELOG・docs/STATUS.md・docs/NEXT.md を更新した後に流し直した
- Verification Gate: full suite PASS 126 / FAIL 0（静的解析・フォーマットの対象は無い）。AC-1 の grep 0 件
- Phase completed

### 2026-12-10 10:56 - VERIFY
- AC-1 の grep 0 件、AC-4 の grep 0 件、`wc -l skills/spec/SKILL.md` は 99、frontmatter の検査と pre-red-gate はこの doc で PASS
- real-path: `/dev-crew:orchestrate` を起動し、R2a-2a で書き換えた本文で進めた。Block 1 で PdM がこの doc を作り、委譲せずに直した
- Phase completed

### 2026-12-10 11:04 - REVIEW
- Codex の敵対的レビュー 1 回（新しいセッション 01a25daa-be2c-7c92-a00d-d83d09a28e45、read-only、10:56〜11:01）。作業ツリーの指紋は前後で一致（1c278d75…）
- Codex review: 直す 4 / 人間に戻す 0 / 記録のみ 2
- 直す 1（P2）: agents/architect.md の Workflow（:47「sync-plan が先に転記・生成済み」、:52「生成主体は sync-plan」）が、PdM が直接作った Cycle doc を前提にしていなかった。「PdM が直接、または sync-plan」にした。この cycle の目的（architect の定義をそろえる）の残り
- 直す 2（P2）: agents/sync-plan.md の SYNC-PLAN 完了エントリの理由が「pre-red-gate が sync-plan の語と Phase completed を求める」のままで、R2a-1 から事実と違う（この doc は SYNC-PLAN の記録が無くても pre-red-gate PASS）。理由を「再開のときに完了したフェーズとして読めるようにする。gate は求めない」にした
- 直す 3（P2）: docs/workflow.md の gate の表に、今回「承認後の plan の書き換えを防ぐ」と書いたが、hash は `## Plan Review Record` より前しか覆わない。「承認後の plan 本文（Record より前）の書き換え」にした
- 直す 4（P2）: .claude/rules/post-approve.md に、今回「必須項目の書式と hash だけ」と書いたが、gate はエントリの `- Phase completed` や plan_file の場所も見る。「だけ」をやめ、見るものを並べた
- 記録のみ 1（P2、元からある欠陥）: agents/sync-plan.md の転記様式（Step 3.5 の固定フィールド）に `override` が無い。BLOCK-overridden の plan を sync-plan で転記すると pre-red-gate が BLOCK する。今回の diff が入れたものではなく、受け入れ条件にも関わらないので直さず、DISCOVERED に回す
- 記録のみ 2（P3）: README.md:33 の「RED/GREEN are always done by Claude workers」（Codex に実装させない、の意味の文。PdM が直接書く流れと読み違える余地がある）
- 直した後: full suite PASS 126 / FAIL 0、AC-1 の grep 0 件。修正の前後で未追跡ファイルは増えていない
- Phase completed

### 2026-12-10 11:06 - DISCOVERED
- sync-plan の転記様式に override が無い（REVIEW の記録のみ 1）→ issue #323
- README.md:33 の文（REVIEW の記録のみ 2）は起票しない。R3（文面を削る）で README を見直すときに扱う
- Phase completed

### 2026-12-10 13:03 - COMMIT
- pre-commit-gate PASS、full suite PASS 126 / FAIL 0。COMMIT 前の md を人間が確認し、コミット・PR・マージを承認
- Phase completed

## Retrospective

### Insight 1

- **Failure**: 消す文面を、Explore で見つけた代表的な言い回し（「必ず委譲」「sync-plan → architect」）で洗い、AC-1 の grep もその言い回しで組んだ。同じ主張を別の言い方で書いた箇所（rules/doc-mutations の「sync-plan を再実行」、red skill の「sync-plan の完了記録」、architect.md の「生成主体は sync-plan」、sync-plan.md の「gate が sync-plan の語を求める」、spec reference の「sync-plan が一次照合」）が残り、承認前のレビューで 9 件、実装後のレビューでさらに 2 件見つかった。AC-1 の grep は 0 件で通っていた
- **Final fix**: 見つかるたびに範囲と AC-1 の型に足し、最後は敵対的レビューの指摘を直した
- **Insight**: 「X は任意になった」のような意味の変更で文書をそろえるときは、言い回しの grep でなく、概念の語（ここでは `sync-plan` と `architect`）を対象ファイル全体で grep し、当たった行を 1 行ずつ「残す / 直す」に分けて plan に貼る。言い回しの 0 件の grep は、列挙した言い回しが消えたことしか示さない

### Insight 2

- **Failure**: gate が何を確かめるかを文書に書くとき、gate の BLOCK 条件の一覧は見たのに、「必須項目の書式と hash だけ」「承認後の plan の書き換えを防ぐ」と書いた。gate はエントリの完了記録や plan_file の場所も見ており、hash は `## Plan Review Record` より前しか覆わない
- **Final fix**: 「だけ」をやめて見るものを並べ、守る範囲を「Record より前の plan 本文」に限った
- **Insight**: 検査の守る範囲を散文で書くときは、「だけ」のような排他の語と、検査の境界（hash の範囲など）を超える主張を書かない。BLOCK 条件の一覧と境界の定義（plan-hash.sh の切り方）の両方から書き写す

### Insight 3

- **Failure**: T-3（書き換える前の対照）を測るとき、grep の対象ファイルを変数に入れて zsh で流し、変数が単語に分かれず「ファイルが無い」で 0 件になった。対照が 1 件以上のはずなので空振りに気付いた
- **Final fix**: grep を bash のスクリプトに書き、`/usr/bin/grep` を明示して流した（20 件）。AC-1 も同じスクリプトで流した
- **Insight**: 0 件を確かめるコマンドは、空振りでも 0 件になる。対象を変数で渡すコマンドは bash のスクリプトにして流し、必ず対照（直す前の 1 件以上）と組で測る

### 想起漏れ

- **設問**: 今回の手戻りは、過去のどの cycle doc を最初に読んでいれば防げたか
- **回答**: docs/cycles/20261111_1105_skill-script-base-paths.md, docs/cycles/20261111_1730_codex-mode-removal.md
