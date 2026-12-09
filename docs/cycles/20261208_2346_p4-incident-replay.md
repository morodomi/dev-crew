---
feature: p4-incident-replay
cycle: 20261208_2346
phase: DONE
complexity: standard
test_count: 27
risk_level: low
retro_status: captured
codex_session_id: "01a25615-da7c-70f2-9751-1f1d1f2fffef"
plan_file: /Users/morodomi/.claude/plans/sparkling-dreaming-bengio.md
created: 2026-12-08 23:46
updated: 2026-12-09 09:14
---

# P4: 事故を評価セットにし、検査を過去の commit に当てて再生する

## Scope Definition

### In Scope
- [ ] scripts/eval-replay.sh（新規）
- [ ] docs/evals/incidents.tsv（新規、8 件）
- [ ] tests/test-eval-replay.sh（新規。一時 repo を作って試す。実物の履歴に依存しない）
- [ ] docs/README.md（docs/evals の行）、docs/NEXT.md（P4 の結果。レビュー役の採点は未着手と書く）、CHANGELOG.md（Added）、docs/STATUS.md

### Out of Scope
- レビュー役・モデルの採点
- REVIEW で直した指摘をセットに入れること
- 既存の gate・skill から eval-replay.sh を呼ぶこと
- run-tests.sh で実物のセットを流すこと（数分かかる。Verification で流す）

### Files to Change (target: 10 or less → 7)
- scripts/eval-replay.sh (new)
- docs/evals/incidents.tsv (new)
- tests/test-eval-replay.sh (new)
- docs/README.md, docs/NEXT.md, CHANGELOG.md, docs/STATUS.md

### 実測した数（2026-12-08）

```
$ grep -rn 'eval-replay\|docs/evals' tests/ skills/ rules/ scripts/ docs/*.md
（0 件。名前を固定するテストは無い）
$ ls scripts/
analyze-cycle-complexity.sh codify-landing.sh decision-ledger.py decision-ledger.sh gates hooks
recall-candidates.sh retro-insight-ledger.sh tfidf-summary.sh validate-cycle-frontmatter.sh validate-yaml-frontmatter.sh
$ grep -n 'cp -Rp' run-tests.sh
377:  cp_err="$(cp -Rp "$BASE_DIR" "$SNAP/agents/dev-crew" 2>&1)"
（run-tests は .git ごと写すが、テストは一時 repo を作り、実物の履歴に頼らない）
```

## Environment

### Scope
- Layer: Backend（bash スクリプト）
- Plugin: なし（dev-crew 本体。`bash run-tests.sh`）
- Risk: 25 (PASS)。新しいスクリプトで、既存の gate と流れは変えない。導入先にも配られるが、呼ぶ skill は無い

### Runtime
- Language: bash 3.2.57、git 2.56

### Dependencies (key packages)
- git（clone --shared・checkout・cat-file・show・rev-parse --local-env-vars）
- mktemp

### Risk Interview (BLOCK only)
(none: Risk 25 PASS)

## Context & Dependencies

### Reference Documents
- docs/NEXT.md - P4（事故を評価セットにする）の位置づけ。P5 の後に流れ全体を考え直す際の材料
- /Users/morodomi/.claude/plans/sparkling-dreaming-bengio.md - 承認済み plan

### Dependent Features
- 既存の gate（scripts/gates/）: 変更しない。`--check` で再生対象として呼べる

### Related Issues/PRs
- 導入先 #285, #291, #292, #295（セットの出どころ）
- リリース後の手直し: review-gate-scope（d1a369c）、onboard-local-rules（ac5d7e9）、hook-path-space（f1d7284）、codex-cli-0159（14b4ad8）

### 背景（plan Context）

NEXT.md の P4（事故を評価セットにする）。新しい検査やレビューの頼み方・モデルを変えたとき、「過去の事故を止められるか」を数で確かめる物差しが無い。P5 の後に流れ全体を考え直す予定で、そのときに手順を外してよいかを判断する材料にもなる。

範囲はユーザーの決定（2026-12-08）で「検査の再生だけ」。
- 作る: 事故のセット（8 件）と、直す前・直した後・今の tree で検査を流して発火を判定するスクリプト
- 作らない: レビュー役・モデルの採点。各ケースに「期待する指摘」を 1 行持たせ、後で手で採点できる形にだけする
- 入れない: REVIEW で直した指摘（cycle の中で直したので、直す前の commit が無い）
- 流れ: 今の流れ（P2 の決定。新しいコードを書く変更）

### 実測（2026-12-08、scratchpad で各 fix commit の変えたテストを直す前の tree に載せて流した）

| id | 出どころ | fix | 直す前に落ちたテスト（直した後は通る） | 落ちた TC |
|---|---|---|---|---|
| i285 | 導入先 #285 | 348a371 | test-pre-red-gate.sh、test-sync-plan-progress-log.sh | TC-R16、TC-06 |
| i291 | 導入先 #291 | 30233dc | test-pre-approve-gate.sh | 全部 rc=127（直す前に gate のスクリプト自体が無い。準備の失敗で、発火と区別できない） |
| i292 | 導入先 #292 | 33333d0 | test-skill-script-paths.sh、test-pre-red-gate.sh | TC-01〜04、TC-R17 |
| i295 | 導入先 #295 | 6d1dfa4 | test-pre-commit-gate.sh、test-skill-script-paths.sh | TC-R1 ほか、TC-02 |
| review-gate-scope | リリース後の手直し（v2.20.1） | d1a369c | test-review-gaps.sh | TC-01 ほか |
| onboard-local-rules | リリース後の手直し | ac5d7e9 | test-local-rules-separation.sh | TC-01 ほか |
| hook-path-space | リリース後の手直し | f1d7284 | test-hooks-structure.sh | TC ID なし（`plugin root with a space` の行） |
| codex-cli-0159 | リリース後の手直し | 14b4ad8 | test-codex-session-unify.sh、test-onboard-tdd-workflow-template.sh、test-orchestrate-codex.sh | TC-08a、TC-03、TC-08 |

fix commit が同時に変えたが差が出なかったテスト（例: i295 の test-adversarial-review.sh、review-gate-scope の test-pre-commit-gate.sh）と、別の変更の TC（i285 の test-codify-insight.sh の TC-28）はセットに入れない。

## Recall

### docs/cycles/20260907_1324_status-derived-numbers.md
- **何が起きたか**: negative 契約を検出側だけで測り、誤検出と検出漏れの修正が往復した
- **当時の前提**: 検査は「検出できること」だけを測ればよい
- **今回も同じ前提か**: No。再生は発火（直す前）と非発火（直した後・今）の両側を同じ実行で測る。TC-02・TC-04 で両側の誤りを固定する

### docs/cycles/20261204_1434_decision-ledger.md
- **何が起きたか**: 実データ（session の記録）の形の前提が合成の fixture と違い、plan の数と REVIEW の直しが実データで崩れた
- **当時の前提**: 合成の fixture で読み方を確かめれば足りる
- **今回も同じ前提か**: No。実物のセットを RED の前に流し、fires の文字列が実際の FAIL の行に出ることを確かめてから TSV に書く（上の実測の表がその結果）

## 受け入れ条件

- AC-1: 実物のセット（8 件）が書式どおりで、id が重複せず、出どころが consumer か post-release で、i291 だけが対象外になっている
  - 確かめ方: テスト TC-13
- AC-2: 再生が 発火 / 発火せず / 判定できない / 対象外 を正しく分ける（直した後で落ちる、commit が無い、fires の断片が FAIL の行に無い、同じ ID の別の理由、前方一致の ID を含む）
  - 確かめ方: テスト TC-01, TC-01b, TC-02, TC-03, TC-03b, TC-03c, TC-04, TC-05, TC-06, TC-07
- AC-3: `--check` が直す前・直した後の履歴付き checkout と今の repo で任意の検査を流し、exit 1 だけを発火として表にする（起動・準備の失敗は判定できない。`--expect-out` で指摘の出力を求められる）
  - 確かめ方: テスト TC-08, TC-08b, TC-08c, TC-08d
- AC-4: 引数とセットの書式の誤り、知らない `--case` は exit 2 で止まり、git の環境変数に左右されない
  - 確かめ方: テスト TC-09, TC-10, TC-11
- AC-5: 実物のセットを再生すると、7 件が発火、1 件が対象外で、exit 0 になる
  - 確かめ方: コマンド `bash scripts/eval-replay.sh . docs/evals/incidents.tsv`
- AC-6: full suite が落ちない
  - 確かめ方: コマンド `bash run-tests.sh`
- AC-7: NEXT.md に P4 の結果とレビュー役の採点が未着手であること、CHANGELOG の `[Unreleased]` に Added がある
  - 確かめ方: コマンド `grep -n 'eval-replay' docs/NEXT.md CHANGELOG.md`

## Test List

一時 repo（git init、署名と hooks を外す）に 3 commit を作る: 欠陥のある版（pre）、直した版とテスト（fix）、さらに後の版。テストは `FAIL TC-..` を出す小さな bash。

### TODO
(none)

### WIP
(none)

### DISCOVERED
- [ARCHITECT 観察のみ] TC-12（pre に弱い版の同じテスト、fix で強くした repo）は、どの AC の「確かめ方」にも列挙されていない（AC-2 は TC-01〜07、AC-3 は TC-08 系、AC-4 は TC-09〜11）。scope 変更ではないので plan は触らず、RED で TC-12 も実装対象に含める

### DONE
- [x] TC-01: Given pre で欠陥、fix で直しテストを足した repo と、fires=`tests/test-a.sh::TC-A1: value wrong` のセット, When 再生する, Then そのケースが `発火` で exit 0
- [x] TC-01b: Given ID の無い FAIL の行（`FAIL path breaks with a space`）と、fires=`tests/test-a.sh::path breaks with a space`, When 再生する, Then `発火`
- [x] TC-02: Given pre でもテストが通るケース, When 再生する, Then `発火せず` で exit 1
- [x] TC-03: Given pre でテストが落ちるが FAIL の行に fires の断片が無いケース（準備の失敗）, When 再生する, Then `判定できない` で exit 1
- [x] TC-03b: Given pre で fires と同じ TC の ID が別の診断文（`TC-A1: setup failed`）で落ちるケース, When 再生する, Then `判定できない`
- [x] TC-03c: Given fires のテストのパスと違うテストの FAIL の行にだけ断片が出るケース, When 再生する, Then `判定できない`
- [x] TC-04: Given fix でもテストが落ちるケース, When 再生する, Then `判定できない` で exit 1
- [x] TC-05: Given repo に無い commit を pre に書いたケース, When 再生する, Then `判定できない`（発火に数えない）で exit 1
- [x] TC-06: Given tests が `-` のケースと発火するケース, When 再生する, Then 前者が `対象外`、全体は exit 0
- [x] TC-07: Given fires=`tests/test-a.sh::TC-R1` で、pre の FAIL の行には `TC-R16` だけが出るケース, When 再生する, Then `判定できない`
- [x] TC-08: Given pre で exit 1 になり fix と今で通る検査と、どこでも exit 1 になる検査, When `--check` で流す, Then 前者は pre だけ発火、後者は pre・fix・今のすべてで発火と表に出て、exit 0
- [x] TC-08b: Given 存在しないコマンド（rc 127）と構文エラー（rc 2）の検査, When `--check` で流す, Then どの版も `判定できない`（発火に数えない）
- [x] TC-08c: Given `git rev-parse HEAD` を出力する検査, When `--check` で流す, Then 直す前と直した後の checkout でそれぞれの commit が出る（履歴付きの checkout で、git を使う検査が過去の版で動く）。元の repo の `git worktree list` と refs は変わらない
- [x] TC-08d: Given 入力ファイルが無いときも指摘のときも rc 1 を返す検査（入力が無いと `not found`、指摘は `record missing` を出す）と `--expect-out 'record missing'`, When `--check` で流す, Then 入力が無い版は `判定できない`、指摘を出した版だけ `発火`
- [x] TC-09: Given 引数が足りない、セットのファイルが無い、ヘッダが無い、列の数が違う行, When 実行する, Then それぞれ exit 2 と usage か理由の行
- [x] TC-10: Given `--case` に存在する id と存在しない id, When 実行する, Then 前者はその 1 件だけを再生し、後者は exit 2
- [x] TC-11: Given `GIT_DIR`・`GIT_WORK_TREE`・`GIT_OBJECT_DIRECTORY=/dev/null`・`GIT_CONFIG_GLOBAL=<不正な設定ファイル>`・`CDPATH` を設定した環境, When 再生する, Then TC-01 と同じ結果
- [x] TC-12: Given pre に弱い版の同じテストがあり、fix で強くした repo, When 再生する, Then fix の版で流して `発火`（pre の弱い版では流さない）
- [x] TC-13: Given docs/evals/incidents.tsv, When 書式を確かめる, Then ヘッダと 7 列、id の重複なし、source が consumer か post-release、tests が `-` なのは i291 だけ、`-` 以外の tests は `tests/test-` で始まる
- [x] TC-14: Given pre の出力が `PASS TC-A1: value wrong (previously FAIL)` と `FAIL TC-A2: setup failed`（rc 1）, When fires=`TC-A1: value wrong` で再生する, Then 行の先頭の語が FAIL でない行は照合しないので `判定できない` で exit 1（先頭に空白と色が付いた FAIL の行は 発火）
- [x] TC-15: Given `--check` で pre の commit だけ、または fix の commit だけが無いセット（検査は exit 0）, When `--check` で流す, Then 無い側だけ `判定できない`、実在する側は検査の結果（`発火せず`）
- [x] TC-16: Given id が `1` の行, When `--case 01` と `--case 1e0` と `--case 1` を指定する, Then 前 2 つは exit 2 と ERROR の行で出力なし、`--case 1` は 発火
- [x] TC-17: Given 不正な fires（`::` が無い・断片が空・パスが tests に無い・tests が `-` で fires が `-` でない・tests が `-` でなく fires が `-` か空）, When 再生する, Then 再生の前に exit 2 と行番号付きの ERROR の行で、stdout は空
- [x] TC-18: Given pre ではテストのパスの親が通常ファイルの行（c1）と普通の行（c2）, When 再生する, Then c1 は `判定できない`、後ろの c2 も出力されて 発火、全体は exit 1
- [x] TC-19: Given ファイル名に `..` が連続する `tests/test-v1..v2.sh` と `tests/../x.sh`、`../x.sh`, When 再生する, Then 連続ドットのファイル名は通常どおり 発火、`..` の要素を持つ 2 つは `判定できない`
- [x] TC-20: Given 改行を含む `--expect-out`, When `--check` と一緒に実行する, Then exit 2 と ERROR の行で、stdout は空
- [x] TC-21: Given pre の commit で tests が clone の外を指すシンボリックリンク、または tests/test-a.sh が外のファイルを指すリンク, When 再生する, Then `判定できない` で、clone の外のファイルの中身は変わらない

## Implementation Notes

### Goal
事故（過去の不具合）を評価セットにし、検査を直す前・直した後・今の tree に当てて「発火するか」を数で確かめる再生スクリプトを作る。範囲は検査の再生だけ（レビュー役・モデルの採点は対象外）。

### Background
新しい検査やレビューの頼み方・モデルを変えたとき、「過去の事故を止められるか」を数で確かめる物差しが無い。P5 の後に流れ全体を考え直す際、手順を外してよいかを判断する材料にもなる。詳細は上の Context & Dependencies の背景と実測表を参照。

### Design Approach (Ambiguity Resolution)

- Data: セットは TSV（1 行目はヘッダ）。列は `id source pre fix tests fires expect`。tests は fix から取るテストのパスを空白区切り、`-` は再生しない（対象外）。fires は `;` 区切りの `<テストのパス>::<断片>` の組で、断片は FAIL の行の固定文字列。TC の ID があるテストでは ID と診断文の一部を含める（TC の ID だけでは、同じ ID が準備の失敗など別の理由でも出るため。例 `tests/test-skill-script-paths.sh::TC-01: 23 relative-path call`）。ID の無いテストは診断文だけでよい（例 `tests/test-hooks-structure.sh::hook commands break under a plugin root with a space`）。断片は RED の前に実物の FAIL の行から写す。expect は期待する指摘を 1 行（採点用。スクリプトは読まない）
- 判定: 発火 = 直した後で全テストが通り、直す前に 1 本以上落ち、fires の各組について、そのテストの直す前の FAIL の行に断片が出る。発火せず = 直す前に全テストが通る。判定できない = commit が無い、checkout が作れない、直した後で落ちる、直す前に落ちたが fires の断片がそのテストの FAIL の行に無い（同じ TC の ID が別の診断文で出た場合を含む）。対象外 = tests が `-`
- fires の照合: 断片の直後が英数字なら一致にしない（`TC-R1` で終わる断片が `TC-R16` の行に一致しないため）
- 終了コード: 再生は、発火と対象外だけなら 0、発火せず・判定できないが 1 件でもあれば 1。引数・セットの書式の誤りは 2
- `--check '<cmd>'`: セットの各ケースの直す前・直した後の checkout と、今の repo（repo_root）で cmd を `bash -c` で流す。cmd の終了コードが 1 なら「発火」、0 なら「発火せず」、それ以外（2・126・127・シグナル）は「判定できない」（起動・準備の失敗を発火に数えない）。ただし既存の gate には、入力ファイルが無いときも指摘のときも 1 を返すものがある（pre-approve-gate.sh）。そのため `--expect-out '<断片>'` を任意で受け、指定されたら「rc 1 かつ出力に断片がある」ときだけ発火、rc 1 で断片が無ければ「判定できない」にする。新しい検査が「直す前で発火し、直した後と今では発火しない」かを見るため。判定は stdout の表に出し、終了コードは正常に流れたら 0
- tree の作り方: commit ごとに `git clone --shared --no-checkout --template=` で一時の clone を作り、`-c core.hooksPath=/dev/null` で `checkout --detach <commit>` する。履歴付きなので git を使う検査も過去の版で動き、元の repo（worktree の一覧・refs）は変えない。再生では fix のテストのファイルを直す前の checkout に上書きする
- 環境: `CDPATH= cd`。スクリプト自身の git の呼び出し（clone・checkout・cat-file・show）は、`git rev-parse --local-env-vars` が挙げる変数（`GIT_DIR`・`GIT_OBJECT_DIRECTORY`・`GIT_WORK_TREE` など）をすべて外し、`GIT_CONFIG_GLOBAL=/dev/null`・`GIT_CONFIG_NOSYSTEM=1` で流す。再生するテストと `--check` の cmd には利用者の設定を残す（テストの一時 repo の commit が user.name などの設定に頼るため）。一時 clone は mktemp -d に作り、終了時に消す
- issue 番号と cycle id はスクリプトとテストのコメントに書かない。セットの列にだけ置く。導入先の名前は入れない

## Verification

```bash
bash run-tests.sh
bash tests/test-eval-replay.sh
bash scripts/eval-replay.sh . docs/evals/incidents.tsv
bash scripts/eval-replay.sh . docs/evals/incidents.tsv --case i285
```

実物のセットの再生は、この cycle の RED の前にも一度流す（試作の読み方で 8 件を判定し、差が出たら Test List に入れる）。

Evidence: (orchestrate が自動記入)

## Progress Log

### 2026-12-08 23:46 - KICKOFF
- Cycle doc created
- Scope definition ready

### 2026-12-08 23:46 - Plan Review (pre-approval)
- codex_session_id: 01a25615-da7c-70f2-9751-1f1d1f2fffef
- review_attempts:
  - {started: 23:36, completed: 23:40, verdict: BLOCK}
  - {started: 23:41, completed: 23:43, verdict: BLOCK}
- findings 要約: attempt 1（BLOCK）: --check が実行エラーを発火に数える、fires が TC の ID だけでは意図した失敗を識別できない、git archive の tree では git を使う検査を比べられない、git の環境変数の隔離が不十分（GIT_OBJECT_DIRECTORY）。4 件とも反映（rc 1 だけを発火、fires をテストと断片の組に、clone --shared の履歴付き checkout、--local-env-vars をすべて外す）。attempt 2（BLOCK、最終の 1 回）: 既存の gate は入力欠落も rc 1 を返すので --check が誤発火する、ID の無い FAIL の行を fires が表せない、GIT_CONFIG_GLOBAL が --local-env-vars に含まれない。3 件ともレビュー後の変更として反映した（--expect-out、断片は ID 不要、スクリプト自身の git は GIT_CONFIG_GLOBAL=/dev/null と GIT_CONFIG_NOSYSTEM=1）。レビューした版の hash（Record 追加前の全体）は e891ce3f83dcadebd91009905e7e9220e99c370f889569d31a3afd83182fe071。レビュー後の変更を人間が承認したため、plan-hash.sh の出力で記録し直した
- unresolved_blocks: なし（attempt 2 の 3 件はレビュー後の変更として反映。再レビューはしていない）
- plan_presented: 2026-12-08 23:44
- reviewed_plan_hash: ff5ae3be65013774cbea04e901c9e41bad085901f4519e6d6986d0e53b1335d5
- override: 2026-12-08 23:44 の AskUserQuestion で、ユーザーが「認める」を選んだ。attempt 2 の 3 件（--expect-out、断片に ID を必須にしない、スクリプト自身の git のグローバル設定を外す）をレビュー後の変更として認め、BLOCK を override して承認に進む
- verdict: BLOCK-overridden
- Phase completed

### 2026-12-08 23:46 - SYNC-PLAN
- Cycle doc generated from plan (Test List 19 items, Plan Review Record transferred)
- Phase completed

### 2026-12-08 23:47 - ARCHITECT
- Post-Transfer Verification: PASS。plan の Plan Review Record 全項目が Cycle doc に転記済み（codex_session_id は frontmatter と Progress Log の両方で一致、reviewed_plan_hash は plan-hash.sh の出力 ff5ae3be... と一致、review_attempts の入れ子 2 行、plan_presented、unresolved_blocks、override、verdict BLOCK-overridden）。Test List 19 件（TC-01〜13、b/c/d 含む）が欠落・改変なく転記され、test_count: 19 と一致。AC-1〜7、Ambiguity Resolution（データ・判定・fires の照合・終了コード・--check・--expect-out・tree の作り方 clone --shared・環境）、Files to Change 7 件（plan 全量）も一致。scope の追加・削除なし
- Design Review Gate: PASS。Files to Change 7 件（10 以下）。plan の 8 件の fix commit と親 commit は git に実在。scripts/eval-replay.sh・docs/evals・tests/test-eval-replay.sh は未作成（新規ファイルのため想定どおり）。scripts/gates/pre-approve-gate.sh は実在。NEXT.md に P4 の記述あり、CHANGELOG に [Unreleased] あり。AC-1 の 8 件・7 発火・1 対象外は実測表と整合
- real-path: `bash scripts/gates/pre-red-gate.sh docs/cycles/20261208_2346_p4-incident-replay.md` が PASS（rc=0）
- 観察のみ 1 件を DISCOVERED に記録（TC-12 がどの AC にも紐付かない）
- verdict: PASS
- Phase completed

### Phase: SYNC-PLAN - Completed at 23:48
**Artifacts**: Cycle doc 生成、Plan Review Record 転記、Test List 19 件
**Decisions**: architecture=commit ごとの clone --shared の履歴付き checkout で検査を再生、test strategy=一時 repo の 3 commit で判定の 4 分類と --check を固定、実物のセットは Verification
**Pre-Review**: verdict=PASS, issues=観察 1 件（TC-12 がどの AC にも紐付かない）を DISCOVERED に記録
**Next Phase Input**: Test List items TC-01 ~ TC-13（19 件）
- Phase completed

### 2026-12-08 23:48 - PRE-RED GATE
- pre-red-gate: PASS

### 2026-12-08 23:51 - RED
- tests/test-eval-replay.sh を作成（TC 19 件: TC-01〜13、b/c/d 含む）。一時 repo に pre・fix・後の 3 commit を作って再生する形で、実物の履歴には依存しない
- `bash tests/test-eval-replay.sh`: PASS 0 / FAIL 19（scripts/eval-replay.sh が無く全 TC が TC ごとに FAIL。RED 状態を確認）
- Phase completed

### 2026-12-08 23:58 - GREEN
- 作ったもの: scripts/eval-replay.sh（再生と --check。commit ごとの clone --shared の履歴付き checkout、git の環境変数と設定を外した sgit、fires は FAIL の行で断片を固定文字列照合し直後が英数字なら不一致）、docs/evals/incidents.tsv（8 行。pre・fix は git rev-parse の 40 桁）
- `bash tests/test-eval-replay.sh`: PASS 19 / FAIL 0
- 実物のセット `bash scripts/eval-replay.sh . docs/evals/incidents.tsv`: 7 件 発火、i291 は 対象外、exit 0（約 34 秒）。fires の断片は変えていない
- full suite `bash run-tests.sh`（事前に pgrep -f 'tests/test-' が空）: PASS 126 / FAIL 0 / TOTAL 126
- Test List: TC-01〜13（19 件）を DONE へ移し [x] にした
- Phase completed

### 2026-12-09 00:03 - REFACTOR
- scripts/eval-replay.sh をチェックリスト（重複・定数・未使用・分割・命名）で確かめ、変更なし（結果の語は R_FIRE などの定数、git は sgit に集約済み）
- Files to Change の文書を更新: docs/README.md（evals の行）、docs/NEXT.md（P4 の結果。レビュー役の採点は未着手）、CHANGELOG.md（Added）
- full suite: PASS 126 / FAIL 0
- Phase completed

### 2026-12-09 00:03 - VERIFY
- `bash tests/test-eval-replay.sh`: PASS 19 / FAIL 0
- `bash scripts/eval-replay.sh . docs/evals/incidents.tsv`: i285・i292・i295・review-gate-scope・onboard-local-rules・hook-path-space・codex-cli-0159 が 発火、i291 が 対象外、rc=0（33.9 秒）
- real-path invocation: 上の実物のセットの再生
- Phase completed

### 2026-12-09 00:27 - REVIEW
- Codex の敵対的レビュー 1 回（新しいセッション 01a2562e-6c5a-7383-9a1d-7e4690009b66、read-only、00:03〜00:11）。作業ツリーの指紋は前後で一致
- Codex review: 直す 8 / 人間に戻す 0 / 記録のみ 0
- 直す 1（P1）: FAIL を行のどこかに含む行を照合していたので、`PASS TC-A1: value wrong (previously FAIL)` の行で発火と誤判定した → 先頭の語が FAIL の行だけを照合（TC-14、TC-14b）
- 直す 2（P1）: --check で片方の commit が無いと、もう片方の検査も流さなかった → 各側を独立に判定（TC-15）
- 直す 3（P2）: --case の検証が awk の数値比較で `01`・`1e0` を通した → 文字列で比べる（TC-16）
- 直す 4（P2）: `::` の無い fires などが書式エラーにならなかった → 再生の前の書式の検証で exit 2（TC-17）
- 直す 5（P2）: 親が通常ファイルだと mkdir -p が set -e で全体を止めた → そのケースを判定できないにして続ける（TC-18）
- 直す 6（P2）: ファイル名の `..` を拒否していた → 要素が `..` のパスと絶対パスだけを拒否（TC-19）
- 直す 7（P2）: 複数行の --expect-out が 1 行の一致で発火した → 改行を含む --expect-out は exit 2（TC-20）
- 直す 8（P2）: pre の checkout のシンボリックリンクをたどって clone の外へ書き込めた → 各要素の -L を確かめ、リンクがあれば判定できない（TC-21）
- 修正役の報告: TC-14〜21 は直す前の scripts/eval-replay.sh で 8 件とも FAIL（PASS 19 / FAIL 8）。PdM の抜き取り: TC-14 の直しを写しの上で元に戻すと TC-14 だけが落ちる（PASS 26 / FAIL 1）
- 直した後: tests/test-eval-replay.sh PASS 27 / FAIL 0、実物のセット 7 件発火・i291 対象外・exit 0、full suite PASS 126 / FAIL 0
- Phase completed

### 2026-12-09 00:27 - DISCOVERED
- ARCHITECT の観察（TC-12 がどの AC にも紐付かない）: TC-12 は RED で作り、GREEN で通った。AC の対応表を直すほどではないので起票しない（reject: 確かめ方が無いのは表の上だけで、テストは full suite で流れている）
- Phase completed

### 2026-12-09 09:14 - COMMIT
- pre-commit-gate PASS。COMMIT 前の md を人間が確認し、コミット・PR・マージを承認
- scripts/eval-replay.sh、docs/evals/incidents.tsv、tests/test-eval-replay.sh を追加。docs/README.md・docs/NEXT.md・CHANGELOG.md・docs/STATUS.md を更新
- Phase completed

---

## Next Steps

1. [Done] KICKOFF <- Current
2. [Next] RED
3. [ ] GREEN
4. [ ] REFACTOR
5. [ ] REVIEW
6. [ ] COMMIT
7. [ ] DONE

## Retrospective

### Insight 1

- **Failure**: 「発火」を決める根拠を、終了コードと出力の語の有無で読んだ。承認前のレビューで、終了コードだけでは準備の失敗（rc 127、入力が無い gate の rc 1）を発火に数えると 2 回 BLOCK され、実装後の敵対的レビューでも、FAIL の語を行のどこかに含む行（`PASS ... (previously FAIL)`）で発火と誤判定する P1 が出た
- **Final fix**: 終了コードは 1 だけを発火にし、`--expect-out` で指摘の出力も求められるようにした。FAIL の行は先頭の語が FAIL の行だけにし、fires は「テストのパスと、TC の ID を含む診断文の断片」の組にした
- **Insight**: 別の道具の出力から判定を読むときは、語の有無でなく出力の構造（終了コードの意味の取り決め、行の先頭の語、どのテストの出力か）で読む。終了コードの意味は道具ごとに違う（同じ repo の gate でも、入力が無いときに 1 を返すものがある）ので、判定を設計する前に、当てる道具の終了コードと出力の形を実物で数える

### Insight 2

- **Failure**: 最後の承認前の再レビュー（1 回まで）が BLOCK のまま 3 件残り、レビュー後の変更として人間の override を取って承認に進んだ。3 件とも、1 回目の指摘を直したときに広げた設計（任意の検査を流す --check、ID の無いテスト、利用者の git 設定）の端だった
- **Final fix**: 3 件を計画に入れ、承認提示の前に AskUserQuestion で override を取り、Plan Review Record に経緯を書いた。実装後の敵対的レビューで、同じ --check の端の欠陥（片側の commit が無いと両側を流さない）がもう 1 件見つかった
- **Insight**: 1 回目のレビューの指摘に応えて設計を広げる（「任意の検査」を受ける、など）と、再レビューの指摘は広げた端に集まる。広げる前に、要件（今回は実物の 8 件の再生）に要るかを問い、要らない一般化は範囲の外に出す

### 想起漏れ

- **設問**: 今回の手戻りは、過去のどの cycle doc を最初に読んでいれば防げたか
- **回答**: 該当なし（Insight 1 の終了コードの取り決めは rules/skill-authoring.md の「Utility script の例外注記」に近いが、そこは呼ぶ側が stdout と exit code を混同しない話で、道具ごとの違いを実物で数える話ではない）
