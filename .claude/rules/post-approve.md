# Post-Approve Action

Plan mode を抜けたら `/orchestrate` を起動する。それだけ。

Codex plan review（承認前レビュー）は plan mode 内、spec Step 8（[skills/spec/reference.md](../../skills/spec/reference.md#step-8-pre-approval-plan-review)）で正規手順として実行済み。承認後の /orchestrate は Cycle doc 作成（PdM が直接、sync-plan は任意）→ pre-red-gate → RED → GREEN → REFACTOR → REVIEW → COMMIT を管理する。

orchestrate の中では、PdM が Cycle doc・テスト・実装を直接書いてよい（委譲は任意）。レビューは実装と別の文脈の敵対的レビューに任せる。

## pre-approval plan review（正規手順）

- **承認前**: plan mode 内、spec Step 8 で `codex exec --sandbox read-only "review plan <path>" < /dev/null` を実行し、findings を draft plan へ直接反映、最終版を1回だけ再レビューする。これが正規の実行経路
- **承認後の plan review 再実行は禁止**: 承認後に Codex plan review を再度実行しない（scope 拡大が実測 3 cycle 連続で発生した旧フローの反省）
- **承認後 findings の 3 分岐**: Cycle doc を作った後（architect を使ったときは Post-Transfer Verification で）、以下の 3 分岐により判断する

| 分岐 | 条件 | アクション |
|------|------|-----------|
| 転記欠落 | Plan Review Record が Cycle doc に反映されていない | Cycle doc を作った役（PdM か sync-plan）が転記を直す |
| scope 実質変更 | 承認済み scope からの実質的な逸脱 | 再承認（AskUserQuestion） |
| 観察のみ | 軽微な観察事項 | DISCOVERED に記録 |

pre-red-gate が確かめるのは、Plan Review (pre-approval) のエントリの形（`- Phase completed` の有無を含む）、転記の必須項目（codex_session_id・review_attempts・reviewed_plan_hash・verdict・unresolved_blocks・override）の書式、frontmatter の plan_file の場所、plan 本文（`## Plan Review Record` より前）の hash。findings 要約や plan_presented の転記漏れは gate では見つからないので、Cycle doc を作った役が plan の Record と突き合わせて確かめる。

## 禁止事項

- `Skill(dev-crew:sync-plan)` の直接呼び出し禁止（sync-plan は Agent であり Skill ではない。使うときは orchestrate の中から Agent() で呼ぶ）
- **承認後の review --plan・Codex plan review の再実行禁止**（plan mode 内・spec Step 8 での実行は正規手順）
