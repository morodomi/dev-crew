---
feature: r2a1-gate-no-sync-plan
cycle: 20261209_1110
phase: DONE
complexity: standard
test_count: 8
risk_level: medium
retro_status: captured
codex_session_id: "01a25882-fce8-7051-b462-2761388c4a9f"
plan_file: /Users/morodomi/.claude/plans/sparkling-dreaming-bengio.md
created: 2026-12-09 11:10
updated: 2026-12-09 11:40
---

# R2a-1: gate が sync-plan の実行を求めないようにする

R2（#320、流れを軽くする）の最初の段。軽い流れで進める。この doc は sync-plan を使わず PdM が直接作った（frontmatter と承認前レビューの記録の転記も PdM が書いた）。計画の全文は plan_file。

## 変える中身

1. pre-red-gate の #2（sync-plan の完了記録）を外す。承認前レビューの記録の strict 契約と hash の照合は残す
2. 旧形式（plan_file も転記も無く `Plan Review` の見出しだけ）を通すのは、ファイル名の日付が 20260717 より前の Cycle doc だけにする
3. plan_file 自体がシンボリックリンクなら BLOCK する
4. commit の Progress Log Completeness Gate（4 フェーズの完了記録）を外す
5. sync-plan の記録を前提にしたテスト（T-02、TC-R16、TC-R13・R14、test-phase-gate の TC-21・22）を直す
6. rules/agent-prompts.md の TC-R16 の記述を直す

## 受け入れ条件

- AC-1: 転記はあるが SYNC-PLAN の記録が無い Cycle doc を、pre-red-gate が通す（TC-R18a）
- AC-2: 旧形式を通すのは、ファイル名の日付が 20260717 より前の Cycle doc だけ（TC-R18b・c・d）
- AC-3: plan_file 自体がシンボリックリンクなら、plan を読む前に BLOCK する（TC-R18e）
- AC-4: 今の strict 契約の判定は変わらない（`bash tests/test-pre-red-gate.sh`）
- AC-5: commit は RED / GREEN / REFACTOR の完了記録を求めない（`! grep -rn 'Progress Log Completeness' skills/commit/ tests/test-phase-gate.sh`）
- AC-6: この doc が、直した pre-red-gate を通る。COMMIT の前に pre-commit-gate も通る
- AC-7: full suite が落ちない

## Test List

### DONE
- [x] TC-R18a: Given strict の転記を持ち、SYNC-PLAN のエントリを持たない Cycle doc, When gate 実行, Then rc=0
- [x] TC-R18b: Given ファイル名が 20261209 の、旧形式の見出しだけの Cycle doc, When gate 実行, Then rc=1 で日付が分かるメッセージ
- [x] TC-R18c: Given ファイル名が 20260315 の同じ形の Cycle doc, When gate 実行, Then rc=0
- [x] TC-R18d: Given ファイル名が日付で始まらない同じ形の Cycle doc, When gate 実行, Then rc=1
- [x] TC-R18e: Given plan_file が信頼する plan ディレクトリの中のシンボリックリンク（外の plan を指す、中の plan を指す）, When gate 実行, Then どちらも rc=1 で境界のメッセージ
- [x] T-02: Given SYNC-PLAN の記録が無く旧形式の見出しがある古い日付の Cycle doc, When gate 実行, Then rc=0
- [x] TC-R13・TC-R14（test-pre-commit-gate）: Given pre-commit-gate が出す Run の行, When 流す, Then 本物の pre-red-gate が `BLOCK:` で止まる
- [x] TC-R18f（REVIEW で追加）: Given 古い日付で、旧形式の見出しがコードブロックの中の例にしか無い Cycle doc, When gate 実行, Then rc=1

## 観察: 外した #2 は sync-plan の実行を強制できていなかった

この doc を作った直後、直す前の pre-red-gate に通すと PASS した。#2 は「SYNC-PLAN か sync-plan という語」と「Phase completed」が同じ `###` エントリにあれば通る。KICKOFF のエントリに「sync-plan・architect は使わない」と書いたので、その否定文の語で満たされた。sync-plan を流さなくても、語を書けば通っていた。

## Progress Log

### 2026-12-09 11:10 - KICKOFF
- 計画の承認（ExitPlanMode）の後、PdM が直接この doc を作った（sync-plan・architect は使わない）
- Phase completed

### 2026-12-09 11:10 - Plan Review (pre-approval)
- codex_session_id: 01a25882-fce8-7051-b462-2761388c4a9f
- review_attempts:
  - {started: 10:55, completed: 10:57, verdict: BLOCK}
  - {started: 10:58, completed: 10:59, verdict: BLOCK}
- findings 要約: attempt 1（BLOCK、最初の設計「転記をやめ plan の原本から読む」）: 承認時点と照合できない、Post-Approve Action が hash の外、plan_file 自体のシンボリックリンク、AC の順序。attempt 2（BLOCK）: digest を取る時点、Post-Approve Action、旧形式の抜け道、hash のテスト。ユーザーの決定で設計を簡素化（plan から読む経路を作らない）。旧形式を日付で限り、シンボリックリンクを拒む。簡素化した版は再レビューしていない
- unresolved_blocks: なし（経路を作らないことと日付の境界で解消。再レビューはしていない）
- plan_presented: 2026-12-09 11:01
- reviewed_plan_hash: e69f0107c3dd113faf3a83b3cf5e41472ade2e93927a533ff7fd0b5f13863e6f
- override: 2026-12-09 11:00 の AskUserQuestion で、ユーザーが「簡素化案にする」を選んだ（レビュー後の変更として認め、BLOCK を override して承認に進む）
- verdict: BLOCK-overridden
- Phase completed

### 2026-12-09 11:14 - RED
- tests/test-pre-red-gate.sh に TC-R18a〜e を足し、T-02 を「sync-plan の記録が無くても通る」に直し、TC-R16 を外した。test-pre-commit-gate.sh の TC-R13・R14 の期待する文言を直した
- 直す前の gate で、T-02・TC-R18a・b・d・e の 5 本が FAIL（PASS 31 / FAIL 5）。TC-R18c は対照（直す前も後も rc=0）。TC-R13 は FAIL
- Phase completed

### 2026-12-09 11:15 - GREEN
- pre-red-gate.sh: #2 を外した。旧形式はファイル名の日付が 20260717 より前のときだけ通す。plan_file 自体がシンボリックリンクなら hash の前に BLOCK
- commit の SKILL.md と reference.md から Progress Log Completeness Gate（と G-02）を外し、test-phase-gate.sh の TC-21・22 を外した
- rules/agent-prompts.md（と mirror）の SYNC-PLAN と TC-R16 の記述を直した
- test-pre-red-gate PASS 36 / FAIL 0、test-pre-commit-gate PASS 37 / FAIL 0、full suite PASS 126 / FAIL 0
- Phase completed

### 2026-12-09 11:16 - PRE-RED GATE
- pre-red-gate: PASS（直した gate で初めて流した。自分を通す gate を自分で直す cycle のため、RED の前ではなく GREEN の後）

### 2026-12-09 11:25 - REVIEW
- Codex の敵対的レビュー 1 回（新しいセッション 01a25897-1dc5-7c92-b804-0ecdcf33a1f5、read-only、11:17〜11:22）。作業ツリーの指紋は前後で一致
- Codex review: 直す 2 / 人間に戻す 0 / 記録のみ 2
- 直す 1（P1）: 旧形式の見出しの検索がコードブロックの中の例も数え、古い日付の doc なら例だけで通った（#2 を外したことで表に出た）。コードブロックの外だけを見る形にし、TC-R18f を足した（直す前の gate で rc=0、直した後 rc=1）
- 直す 2（P3）: TC-R18e は fixture の hash が一致していたので、plan を読んでから止める実装と区別できなかった。外を指すリンクの場合は一致しない hash を書いた。変異（シンボリックリンクの検査を外す）で TC-R18e が落ちることを確かめた
- 記録のみ 1（P2）: `20260631` のような実在しない日付も旧形式の例外を受ける。命名規約の外の入力で、例外を悪用するなら実在する古い日付を付ければ済むので、日付の妥当性を確かめても守りは増えない
- 記録のみ 2（P2）: plan_file を検査の途中で差し替えると、リンクの判定と読み取りで別のファイルを見得る（TOCTOU）。手順の守りの gate で、並行して plan を差し替える入力は現実的でない。再現もできていない
- 直した後: test-pre-red-gate PASS 37 / FAIL 0、full suite PASS 126 / FAIL 0、この doc は直した pre-red-gate を通る
- Phase completed

### 2026-12-09 11:40 - COMMIT
- pre-commit-gate PASS（sync-plan を使わずに作ったこの doc で）。COMMIT 前の md を人間が確認し、コミット・PR・マージを承認
- Phase completed

## Retrospective

### Insight 1

- **Failure**: 最初の設計（転記をやめ、承認前レビューの記録を plan の原本から読む）は、承認前の Codex plan review で 2 回 BLOCK した。期待する hash と verdict を、書き換え可能な plan 自体から読むと承認時点と照合できない。照合のための digest を足すと、取る時点と、承認前の gate と読む範囲のずれが次の穴になった
- **Final fix**: ユーザーの決定で簡素化した。転記の経路と照合は残し、sync-plan の実行を求める検査だけを外した。外したことで開く穴（旧形式の抜け道）は日付で塞いだ
- **Insight**: 「工程を外す」変更では、その工程が守っていた性質（ここでは承認時点の記録が後から変わらないこと）を別の場所で守り直す設計を足さない。工程を任意にするだけで済む形（転記を書く役を限らない）を先に探す。守り直す設計は、それ自体が新しい照合の仕組みになり、レビューの指摘がそこに集まる

### Insight 2

- **Failure**: 外した #2 は、sync-plan の実行を強制できていなかった。「sync-plan という語と Phase completed が同じエントリにある」だけを見ていたので、「sync-plan は使わない」と書いたエントリでも通った。この cycle の doc で、直す前の gate が PASS して初めて分かった
- **Final fix**: #2 は外した（強制できていなかったので、外しても守りは減らない）
- **Insight**: 文字列の有無で工程の実行を確かめる検査は、その文字列を含む否定文や例でも通る。工程を外すか決める前に、その検査が実際に何を止めているかを、工程を流さずに語だけを書いた入力で確かめる

### 想起漏れ

- **設問**: 今回の手戻りは、過去のどの cycle doc を最初に読んでいれば防げたか
- **回答**: 該当なし（Insight 1 の「守り直す設計を足さない」は P4 の Insight 2「レビューの指摘に応えて設計を広げると端に指摘が集まる」と近いが、P4 は設計を広げた側、今回は工程を外すときに守り直す側）
