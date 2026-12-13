---
feature: r2b-fail-before-fix
cycle: 20261213_2307
phase: DONE
complexity: complex
test_count: 22
risk_level: medium
retro_status: captured
codex_session_id: "01a26f84-57f7-7bc1-8f3c-f32f8d358681"
plan_file: /Users/morodomi/.claude/plans/20261213_r2b-fail-before-fix.md
created: 2026-12-13 23:07
updated: 2026-12-13 23:46
---

# R2b: 「直す前に落ちるテスト」を COMMIT の前に決定論で確かめる

#320（R2）の最後の段。この doc は PdM が `skills/spec/templates/cycle.md` に従って直接作った。計画の全文（変える中身・判定の語・決めたこと）は plan_file（承認した plan を cycle 専用のパスに写したもの）。

## Scope Definition

### In Scope
- scripts/gates/fail-before-fix.sh（新規）、scripts/lib/replay-tree.sh（新規）、scripts/eval-replay.sh、scripts/gates/pre-commit-gate.sh
- skills/commit/SKILL.md、.claude/dev-crew.json
- tests/test-fail-before-fix.sh（新規）
- skills/spec/templates/cycle.md、skills/orchestrate/steps-subagent.md、skills/orchestrate/steps-teams.md、docs/workflow.md
- CHANGELOG.md、docs/STATUS.md、docs/NEXT.md、この doc

### Out of Scope
- 導入先の言語のテスト（R4）、onboard が配る dev-crew.json
- commit skill のインラインの検査 1〜4 の写しの書き換え・削除（R3）、RED の skill の手順の書き換え
- 対象外を機械で見分けること。「実装が無いだけで落ちた」と「古い動きで落ちた」の機械での区別（ユーザーの決定、2026-12-13）

### Files to Change (target: 10 or less → 15)
- scripts/gates/fail-before-fix.sh (new), scripts/lib/replay-tree.sh (new), scripts/eval-replay.sh, scripts/gates/pre-commit-gate.sh
- skills/commit/SKILL.md, .claude/dev-crew.json
- tests/test-fail-before-fix.sh (new)
- skills/spec/templates/cycle.md, skills/orchestrate/steps-subagent.md, skills/orchestrate/steps-teams.md, docs/workflow.md
- CHANGELOG.md, docs/STATUS.md, docs/NEXT.md
- docs/cycles/20261213_2307_r2b-fail-before-fix.md (new)

## Environment

### Scope
- Layer: Backend（bash の gate）
- Plugin: なし（dev-crew 本体。`bash run-tests.sh`）
- Risk: 45 (WARN)

### Runtime
- Language: bash 3.2

### Dependencies (key packages)
- git、python3（dev-crew.json の読み取りだけ）

## Context & Dependencies

### Reference Documents
- docs/research/harness-rethink-2026-12.md - R2b の根拠（:35）
- scripts/eval-replay.sh - 共有する clone の作り方と FAIL の行の読み方
- run-tests.sh - スナップショットの置き方（build_snapshot）

### Related Issues/PRs
- Issue #320: R2: 流れを軽くする

## Recall

### docs/cycles/20261208_2346_p4-incident-replay.md
- **何が起きたか**: 「発火」を終了コードと語の有無で読み、準備の失敗や行のどこかに FAIL を含む行を発火と誤判定した。1 回目のレビューに応えて設計を広げると、再レビューの指摘は広げた端に集まった
- **当時の前提**: 判定は出力の構造で読み、要件に要らない一般化は範囲の外に出す
- **今回も同じ前提か**: Yes。「落ちる」は rc≠0 かつ先頭の語が FAIL の行。導入先への一般化は R4 に出す

### docs/cycles/20261118_2304_pre-red-gate-record.md
- **何が起きたか**: 記録の行の検査で、本文のコード例の PASS、空の理由 + 注記、C ロケールの全角空白、`~~~` のコードブロックが抜けた
- **当時の前提**: 注記を許す書式は、空の値 + 注記と多バイトの空白を負例に入れ、2 ロケールで流す
- **今回も同じ前提か**: Yes。対象外の行は検査 4 と同じ関数で読み、TC-06 に同じ負例を入れる

## 受け入れ条件

- AC-1: 直す前の版で落ち、今の版で通るテストを足した cycle は PASS。直す前にも通るテストだけの cycle、テストの無い cycle、今の版で落ちる cycle は BLOCK
  - 確かめ方: テスト TC-01, TC-02, TC-03, TC-04, TC-07
- AC-2: 対象外の理由を書いた cycle は通り、空の理由・全角空白や U+00A0 だけ・コードブロック（字下げのあるものを含む）の中・Progress Log の外の行では通らない。今の版で落ちるとき・判定できないときは対象外でも BLOCK
  - 確かめ方: テスト TC-05, TC-06, TC-03, TC-14
- AC-3: 未追跡の新しいテスト、branch に途中の commit がある cycle、tests/ の fixture の変更、rename、空白や非 ASCII を含む名前を正しく扱い、リンクや `..` を含むパスは判定できないにし、gate は作業ツリーを変えない。repo の 2 つ上の文書を読むテストも両側で同じ入力で流れる
  - 確かめ方: テスト TC-08, TC-09, TC-10, TC-11, TC-15, TC-16, TC-18
- AC-4: key の無い repo（導入先）では今と同じ動きで、eval-replay は lib に移した後も同じ結果を出す。commit skill を直接起動しても検査 5 を通る
  - 確かめ方: テスト TC-12, TC-13, TC-17
- AC-5: この cycle 自身が、有効にした dev-crew で pre-commit-gate を通る。直す前の FAIL の行に、古い pre-commit-gate の動きで落ちた TC（TC-04 など、実装が無いだけでは落ちない TC）が入っている
  - 確かめ方: コマンド `bash scripts/gates/pre-commit-gate.sh docs/cycles/*_r2b-fail-before-fix.md`
- AC-6: full suite が通る
  - 確かめ方: コマンド `bash run-tests.sh`

## Test List

### TODO
(none)

### WIP
(none)

### DISCOVERED
(none)

### DONE
- [x] TC-01: Given main の上で scripts/x.sh を直し、直す前に FAIL の行を出して落ちる tests/test-x.sh を足した作業ツリー, When fail-before-fix.sh, Then exit 0・`RESULT: PASS`。pre-commit-gate（key あり）も PASS
- [x] TC-02: Given 直す前にも通るテストだけを変えた作業ツリー, When fail-before-fix.sh / pre-commit-gate, Then `RESULT: PASSES_BEFORE`・exit 1 / BLOCK
- [x] TC-03: Given 今の版で落ちるテスト（対象外の entry もある）, When pre-commit-gate, Then `FAILS_NOW` で BLOCK
- [x] TC-04: Given tests/ を変えない作業ツリー、対象外の entry 無し, When pre-commit-gate, Then `NO_TESTS` で BLOCK し、出力に entry の書き方がある
- [x] TC-05: Given TC-04 に `### ... - FAIL-BEFORE-FIX` と `- fail-before-fix: 対象外（文書だけの変更）`, When pre-commit-gate, Then PASS で理由と RESULT を出す
- [x] TC-06: Given 対象外の理由が空・空 + 注記・全角空白だけ・U+00A0 だけ・コードブロックの中（字下げ 0〜3 の ``` と ~~~、4 つの backtick の中に 3 つの backtick の行がある入れ子）・Progress Log の外・最後でない entry にだけある, When pre-commit-gate を C と UTF-8 の両ロケールで, Then すべて BLOCK。同じ形の PRE-RED GATE の行に対して検査 4 も同じ答え
- [x] TC-07: Given 直す前に rc≠0 で FAIL の行を出さない（構文エラーの）テストだけ, When fail-before-fix.sh, Then PASS にしない（`PASSES_BEFORE`）
- [x] TC-08: Given 新しいテストが未追跡, When fail-before-fix.sh, Then 対象に入り PASS
- [x] TC-09: Given feature branch に直しの commit が 1 つあり、作業ツリーにも続きの変更, When 既定の基点で, Then 基点は main との merge-base で PASS
- [x] TC-10: Given tests/ の fixture（test-*.sh でない）を変え、テストがそれを読む, When fail-before-fix.sh, Then fixture は直す前の clone に重なり、流すのは test-*.sh だけ
- [x] TC-11: Given 重ねる先のパスの親がシンボリックリンク / 重ねる元のテストがシンボリックリンク / 基点が無い, When fail-before-fix.sh, Then `RESULT: UNKNOWN`・exit 1。どの TC でも前後で repo の `git status --porcelain` とファイルの hash が同じ
- [x] TC-12: Given dev-crew.json が無い・key が無い・`false`・`"true"`（文字列）・入れ子の object の中だけに true, When pre-commit-gate（テストを足さない cycle）, Then 検査 5 は SKIP し PASS。トップレベルの true を行を分けて書いたときは有効（NO_TESTS で BLOCK）。壊れた JSON は BLOCK
- [x] TC-13: Given lib に移した後の eval-replay.sh, When tests/test-eval-replay.sh, Then 今までと同じ結果（full suite の中で確かめる）
- [x] TC-14: Given 今の版で落ちるテスト（FAIL の行を出すものと、構文エラーのもの）があり、直す前の clone が作れず、対象外の entry もある, When pre-commit-gate, Then `FAILS_NOW` で BLOCK。基点そのものが無いときは `UNKNOWN` で BLOCK。子が rc 0 で `PASS` 以外の 1 行目を返す・1 行目が無いときも BLOCK
- [x] TC-15: Given テストを rename した作業ツリー、空白と非 ASCII を名前に含むテスト, When fail-before-fix.sh, Then どちらも対象に入り、直す前の clone の同じパスに重なる
- [x] TC-16: Given repo の 2 つ上に `docs/test_architecture.md` があり、テストがそれを読む, When fail-before-fix.sh, Then 両側で読めて、読めないことで落ちない
- [x] TC-17: Given commit skill の SKILL.md, When Pre-COMMIT Gate の一覧, Then pre-commit-gate.sh を Base directory からの相対で呼ぶ行がある
- [x] TC-18: Given テストの変更を index に積んだ後、作業ツリーで別の内容に変えた（MM）, When fail-before-fix.sh, Then `UNKNOWN`。repo の `.git` がファイルのときも `UNKNOWN`。テストが `GIT_DIR` を環境から受け取っても元の repo の git に触れない

## Implementation Notes

### Goal
RED の「直す前に落ちる」をモデルの申告でなく gate の実行で確かめる。

### Background
R2a で gate はフェーズの順の記録を求めなくなった。順を守らせたかった性質は「直す前に落ちるテストがある」こと。

### Design Approach
plan_file の「変える中身」1〜6 のとおり。

## Verification

```bash
bash tests/test-fail-before-fix.sh
bash run-tests.sh
bash scripts/gates/fail-before-fix.sh .
bash scripts/gates/pre-commit-gate.sh docs/cycles/20261213_2307_r2b-fail-before-fix.md
```

real-path: この cycle の COMMIT の前に、有効にした dev-crew で pre-commit-gate を流し、新しいテストが直す前の版（main）で落ちることを gate 自身が確かめる。

Evidence: (orchestrate が自動記入)

## Progress Log

### 2026-12-13 23:07 - KICKOFF
- 計画の承認の後、PdM がテンプレートに従ってこの doc を作った。sync-plan と architect は使っていない
- 承認した plan を `/Users/morodomi/.claude/plans/20261213_r2b-fail-before-fix.md` に写した。cmp で全体が同一、plan-hash.sh の hash は 49799d4f7562c4234b1b8483f91f9f9ee41d98518d934a726d047135a8f54adc
- spec の版の確認で不一致（インストール 2.28.0、repo 2.28.1）が出た。ユーザーの選択で承認の前に plugin を更新し、2.28.1 を確かめた
- Phase completed

### 2026-12-13 23:07 - Plan Review (pre-approval)
- codex_session_id: 01a26f84-57f7-7bc1-8f3c-f32f8d358681
- review_attempts:
  - {started: 22:07, completed: 22:10, verdict: BLOCK}
  - {started: 22:12, completed: 22:14, verdict: BLOCK}
- findings 要約: attempt 1（BLOCK、7 件）: 準備の失敗でも PASS になる、ANSI の色付きの FAIL の行を見落とす、両側の環境が違い今の版が作業ツリーで流れる、基点の失敗が今の版の失敗を隠す、commit skill の直接起動が検査 5 を通らない、git の拾い方（NUL 区切り・rename・環境変数）、対象外の読み取りの穴（U+00A0・字下げの fence）。7 件とも反映（1 件目は FAIL の行を出力に載せ AC-5 を強めた）。attempt 2（BLOCK、最終の 1 回、6 件）: 期待する診断文を求めるべき、今の版の構文エラーと基点が無いときの判定、コピーが元の git に触れる、index と作業ツリーの食い違い、fence の長さ、JSON のトップレベルの真偽値。1 件目は人間の判断で採らない（機械では区別しない、FAIL の行を人が見る）。残り 5 件はレビュー後の変更として反映した（再レビューはしていない）
- unresolved_blocks: なし（attempt 2 の 1 件目は人間が採らないと決めた。残り 5 件はレビュー後の変更として反映。再レビューはしていない）
- plan_presented: 2026-12-13 22:24
- reviewed_plan_hash: 49799d4f7562c4234b1b8483f91f9f9ee41d98518d934a726d047135a8f54adc
- override: 2026-12-13 22:23 の AskUserQuestion で、ユーザーが「機械では区別しない」と「認める」を選んだ。attempt 2 の BLOCK を override して承認に進む
- verdict: BLOCK-overridden
- Phase completed

### 2026-12-13 23:08 - PRE-RED GATE
- pre-red-gate: PASS（PdM が作った doc。作った直後に流した。validate-cycle-frontmatter も rc=0）

### 2026-12-13 23:11 - RED
- PdM が tests/test-fail-before-fix.sh を直接書いた（委譲なし）。Test code created, 47 tests failing（PASS 1 / FAIL 47）
- 落ちた理由は 2 種類。fail-before-fix.sh が無い（rc 127）ものと、今の gate の動きで落ちるもの。後者は TC-05・TC-06 の検査 5・TC-12・TC-14 で、今の pre-commit-gate は検査 5 を持たず PASS する。TC-06 の検査 4 では、字下げ 3 の fence・4 つの backtick の入れ子・C ロケールの U+00A0 の 3 種で、今の検査 4 が PASS する（UTF-8 の U+00A0 は今も BLOCK）
- 通った 1 件は TC-06 positive-with-note（正例。今の gate でも通るのは正しい）
- Phase completed

### 2026-12-13 23:19 - GREEN
- PdM が直接実装した（委譲なし）。scripts/lib/replay-tree.sh（sgit・replay_clone・path_has_symlink・strip_ansi・テスト用の env）を新しく作り、eval-replay.sh をそれに載せ替えた（tests/test-eval-replay.sh は 27 / 0 のまま）。scripts/gates/fail-before-fix.sh を新しく作った。pre-commit-gate.sh に検査 5 と、検査 4・5 が共有する last_entry_body・reason_nonblank を足した。commit skill に正本の gate の呼び出し（5 番）、dev-crew.json に key、steps-subagent・steps-teams・cycle テンプレート・workflow.md に 1 段ずつ
- Implementation complete, all tests passing。tests/test-fail-before-fix.sh は 48 / 0、full suite は 128 / 0
- Test List の TC-01〜TC-18 を DONE にした（TC-13 は full suite の test-eval-replay.sh で確かめた）
- real-path: `bash scripts/gates/fail-before-fix.sh .` は RESULT: PASS（基点 c30be6ef2432、直す前に tests/test-fail-before-fix.sh が 47 件の FAIL の行で落ち、今は通る）。直す前の FAIL の行には、実装が無いだけの TC-01〜04 に加え、古い pre-commit-gate の動きで落ちた TC-05・TC-06 が入っている（AC-5）。約 17 秒
- Phase completed

### 2026-12-13 23:19 - REFACTOR
- 改善はしていない（チェックリストの重複・定数化・未使用・分割・命名を見て、直す箇所なし。テストの fixture の作り方の重複（TC-11a と TC-14a のリンクの基点）はテストの変更になるので残した）
- Verification Gate: full suite 128 / 0（run-tests.sh、rc=0）。静的解析: shellcheck は入っていない。変えた bash 5 本に `bash -n` を当てて構文エラー 0。フォーマットの道具は無い
- Phase completed

### 2026-12-13 23:21 - VERIFY
- `## Verification` の 1〜3 を流した: tests/test-fail-before-fix.sh 48 / 0、run-tests.sh 128 / 0、fail-before-fix.sh . は RESULT: PASS（real-path、GREEN の記録）。4（pre-commit-gate）は COMMIT の前に流す（今は REVIEW が無いので BLOCK するのが正しい）
- Phase completed

### 2026-12-13 23:34 - REVIEW
- 敵対的レビュー 1 回: Codex の新しいセッション（23:20〜23:25、read-only）。対象はこの cycle で変えた 12 ファイル（session の開始時からある無関係の未追跡ファイル 5 件は外した）。worktree-fingerprint の前後は同じ。判定は BLOCK、指摘 6 件（P1 3・P2 2・P3 1）。6 件とも finding-in-diff で diff の中（rc 0）
- 修正役（green-worker、sonnet）が振り分けて直した。再現する TC-19〜22 を先に足し、修正前に 9 件が落ちることを確かめてから直した
  - 直す: (1) P1 Progress Log の後ろの `# Appendix`・字下げした `## Appendix` の下の対象外で通る → last_entry_body が字下げ 3 文字までの h1・h2 で節を閉じる（検査 4 にも効く。TC-19）。(2) P1 `{"fail_before_fix": true}` で検査 5 が飛ぶ → 綴りかバックスラッシュがあれば python で読む（TC-20）。(3) P1 `NaN` を壊れた JSON として BLOCK しない → NaN・Infinity・-Infinity を拒む（TC-20）。(4) P2 リンクだけの変更が NO_TESTS で対象外になる、リンクのテストが拒む前に走る → tests/ のパスの検査を NO_TESTS と今の版の実行の前に移した（TC-21）。(5) P2 改行で終わるディレクトリ名で重ねる先がずれる → `${p%/*}` にした（TC-22）
  - 記録のみ: P3 出力に NUL があると FAIL の行の抽出が `Binary file matches` になり、人が見る行が消える（判定は変わらない）
  - (5) は受け入れ条件（空白・非 ASCII）の外の入力で、規則では「人間に戻す」に当たる。修正役は「直す」にした。直しは 1 行でほかの動きを変えないので、PdM はこの振り分けを受け入れた
- PdM の確かめ: 変えたファイルは報告の 3 本と一致（git status）、未追跡ファイルの増減なし、tests/test-fail-before-fix.sh 58 / 0、full suite 128 / 0（REFACTOR の 128 / 0 から新たな失敗なし）、real-path `fail-before-fix.sh .` は RESULT: PASS（直す前に 57 件の FAIL の行）
- Codex review: 直す 5 / 人間に戻す 0 / 記録のみ 1
- Phase completed

### 2026-12-13 23:34 - DISCOVERED
- P3（NUL を含む出力で FAIL の行が消える）は記録のみ。起票しない（判定は変わらず、実害の記録が無い）
- commit skill のインラインの検査 4 の写しは、正本の gate より緩い（字下げの fence・入れ子の fence・C ロケールの U+00A0・h1 や字下げした h2 で節を閉じない）。計画で範囲外とし、5 番の正本の gate の呼び出しで覆う。写しを消すかは R3（docs/NEXT.md の次の一手）で扱うので起票しない
- Phase completed

### 2026-12-13 23:46 - COMMIT
- pre-commit-gate PASS（検査 5 がこの cycle 自身で流れ、RESULT: PASS）。COMMIT 前の md（検査 4 が厳しくなる 4 点を含む）を見せ、ユーザーが「commit して PR を作る」を選んだ（23:45）
- skills/ の変更は commit skill の 1 行と orchestrate の steps の 1 段で、skill の一覧は変わらないので README・AGENTS・CLAUDE は更新しない
- Phase completed

## Retrospective

### Insight 1

- **Failure**: 承認前の 2 回目のレビューの指摘に応えて、「key の綴りが無ければ python を呼ばない」という grep の早道を dev-crew.json の読み取りに足した。実装後の敵対的レビューで、JSON の escape（`fail_before_fix`）は grep に当たらず python には有効な key になり、検査 5 が黙って飛ぶ P1 が出た。同じ読み取りで、python の json が非標準の `NaN` を受け付ける P1 も出た
- **Final fix**: 早道は「綴りか、バックスラッシュがあれば」python で読む形にし、NaN・Infinity・-Infinity を拒んだ（TC-20）
- **Insight**: 本物の解析の前に、速さのための文字列の早道を置くときは、早道で飛ばす入力の集合が、本物の解析で「該当なし」になる入力に必ず含まれることを確かめる。符号化（escape・別表記）のある書式では、表面の綴りで探す早道は解析より狭くなる。解析器が受け付ける非標準の値（NaN など）も、仕様の外として拒むかを決めて負例に入れる

### Insight 2

- **Failure**: Progress Log の entry を読む関数を、承認前のレビューの指摘（字下げの fence・fence の長さ・U+00A0）に応えて直したが、節の閉じ方（`## ` だけで閉じる）は旧い awk のまま残した。実装後のレビューで、Progress Log の後ろの `# Appendix` や字下げした `## Appendix` の下の対象外で通る P1 が出た。Markdown の構造の読み違いは 20261020_0955 #3・20261118_2304 #1 に続いて 3 回目
- **Final fix**: 字下げ 3 文字までの h1・h2 で節を閉じるようにし、TC-19 で 4 種の見出しを固定した
- **Insight**: gate で Markdown の節を切り出すときは、レビューの指摘を 1 件ずつ足すのでなく、最初に CommonMark のブロックの規則（見出しと fence は字下げ 3 文字まで、fence は文字と長さで閉じる、上位の見出しは下位の節を閉じる）を表にし、規則ごとに負例を Test List に入れる。1 つの規則を直すときは、同じ関数のほかの規則も表と突き合わせる

### Insight 3

- **Failure**: 修正役が escape の key の再現テストを書いたとき、ツールの入力が `_` を `_` に解釈し、fixture に綴りがそのまま入ってテストが偽の緑になった
- **Final fix**: fixture を bash の変数 `BS='\'` で組み立て直し、「fixture に綴りが残っていない」ことを assert した
- **Insight**: escape や制御文字を含む fixture は、書いた経路（ツールの入力、heredoc、printf）が文字を解釈しうる。fixture を作った後に、狙ったバイト列になっていることを assert してから本体を流す

### 想起漏れ

- **設問**: 今回の手戻りは、過去のどの cycle doc を最初に読んでいれば防げたか
- **回答**: docs/cycles/20261118_2304_pre-red-gate-record.md, docs/cycles/20261020_0955_review-gaps.md
