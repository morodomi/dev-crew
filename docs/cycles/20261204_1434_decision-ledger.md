---
feature: decision-ledger
cycle: 20261204_1434
phase: DONE
complexity: standard
test_count: 18
risk_level: low
retro_status: resolved
codex_session_id: "01a23f0a-6696-7ac0-9d69-6466f1de508f"
plan_file: /Users/morodomi/.claude/plans/sparkling-dreaming-bengio.md
created: 2026-12-04 14:34
updated: 2026-12-07 11:05
---

# 人間の判断点を機械的に数える台帳（P1 測る）

## Scope Definition

### In Scope
- [ ] `scripts/decision-ledger.sh`（新規）: 入口。`python3` が無ければ exit 2 で理由を stderr に出す。あれば `decision-ledger.py` に引数を渡す
- [ ] `scripts/decision-ledger.py`（新規）: サブコマンド `record [--projects-dir DIR] [--ledger FILE]`・`summary [--ledger FILE]`。使い方の誤り・存在しない projects_dir は exit 2
- [ ] `tests/test-decision-ledger.sh`（新規）
- [ ] docs/NEXT.md の P1 に、手で流すことと、30 日より短い間隔で `record` を流すことを 1 行
- [ ] CHANGELOG `[Unreleased]`、docs/STATUS.md

### Out of Scope
- REVIEW の振り分けの集計 (Reason: cycle doc は残るので、記録の形式が揃ってから別に作る。plan review の削除提案)
- 待ち時間・検討時間の計測 (Reason: 離席の扱いを決めてから)
- 質問の中身の分類 (Reason: LLM の判定になる。機械で数えた数字だけを残す)
- Block 0 の通知、hook、cron への組み込み (Reason: 数字を何回か使って役に立ってから)
- リリース後の手直しの数 (Reason: CHANGELOG と issue が残るので、今は手で数える)
- 導入先の repo に台帳やスクリプトを置くこと

### Files to Change (target: 10 or less → 6)
- scripts/decision-ledger.sh (new)
- scripts/decision-ledger.py (new)
- tests/test-decision-ledger.sh (new)
- docs/NEXT.md (edit)
- CHANGELOG.md (edit)
- docs/STATUS.md (edit)

### 実測した数（2026-12-04）

```
$ find ~/.claude/projects -maxdepth 2 -name '*.jsonl' -exec stat -f '%Sm' -t '%Y-%m-%d' {} + | sort | head -1
2026-11-02
$ du -sh ~/.claude/projects
2.7G
$ grep -n cleanupPeriodDays ~/.claude/settings.json
（0 件。既定の 30 日）
$ grep -rn 'decision-ledger' tests/ skills/ rules/
（0 件）
```

使い捨ての計測（scratchpad、repo の外）の結果: dev-crew を使った session 25 件、質問 427 問、推奨付き 348 問のうち推奨どおり 281 問、別の選択肢 28 問、自由記述 39 問、推奨なし 53 問、解析不能 25 問。session ごとの件数と session ID は scratchpad の `sessions.json` に残っている（Verification で突き合わせる）。

逆向き契約: 新規ファイルのみで、既存テストが名前や数を固定しているものは無い（上の grep が 0 件）。

### 止める基準
- 既存テストの手直しが要り、それが仕様の変更を伴うと分かったら止めて人間に戻す（今回は 0 の想定）
- 実データでの `record` の結果が、使い捨ての計測と食い違い、session ごとに突き合わせても差を説明できないときは止める

## Environment

### Scope
- Layer: Backend（手で流すスクリプト 1 本と、そのテスト）
- Plugin: なし（dev-crew 本体。`bash run-tests.sh`）
- Risk: 20 (PASS)。新しいスクリプトの追加だけで、既存の skill・gate・hook の動きは変えない。書き込むのは repo の外の台帳だけ

### Runtime
- Language: bash 3.2（入口）、Python 3（JSONL の読み取り。手元は 3.14.7。leak-guard.sh → leak-guard.py と同じ形）

### Dependencies (key packages)
- Python 標準ライブラリのみ

### Ambiguity Resolution
- 対象の session: `<projects_dir>/*/*.jsonl` の直下だけ（subagent の記録は下の階層にあり、読まない）。`isSidechain: true` の行は読まない。dev-crew の skill を 1 回以上使った session だけを数える。判定は Skill の tool_use の `input.skill` が `dev-crew:` で始まる、またはメッセージ本文に `<command-name>/dev-crew:...</command-name>` がある
- 重複: 1 つの session の中で、同じ tool_use の id は最初の 1 回だけ数える（実データで同じ id・同じ入力が 12 組あった。全 session では 21 件）。同じ id で入力が違うときは、最初を採って stderr に警告を出す
- 質問の数え方: AskUserQuestion の tool_use 1 回を 1 ask、その `questions` の要素 1 つを 1 問
- 答えの有無を先に見る: 対応する tool_result の本文に `"<質問文>"="` が無い（tool_result が無い・拒否・解析不能）質問は、形式に関わらず unparsed
- 答えのある複数選択（`multiSelect: true`）の質問: `multi_select` に数え、推奨どおりの判定には入れない（実データの答えは label を `, ` でつなぎ、自由記述が混ざることもある）。multi_select は答えの種類ではなく質問の形式の数
- 答えのある単一選択の質問: `"<質問文>"="` の直後が「選択肢の label + `"`」で始まるかを見る
  - 推奨（label に `Recommended` か `推奨` を含む）の label → took_rec
  - 推奨でない label → other_option
  - どの label でもない → free_text
  - with_rec は、推奨の付いた単一選択の質問のうち答えを判定できた数（took_rec + 推奨付きの other_option + 推奨付きの free_text）。推奨どおりの割合は took_rec / with_rec。unparsed は分母に入れず、別に出す
- 月: tool_use を含む JSONL 行のトップレベルの `timestamp`（UTC の ISO 8601）の先頭 7 文字 `YYYY-MM`（tool_use のブロックの中には timestamp が無い。実データでは 276 件中 275 件がトップレベルにあり、1 件はどこにも無い）。行に timestamp が無ければ `unknown`。1 つの session が月をまたげば、月ごとに別の行にする（質問した月で数える）
- 台帳: 既定は `${XDG_DATA_HOME:-$HOME/.local/share}/dev-crew/decision-ledger.tsv`。`--ledger <file>` で変えられる。1 行目はヘッダ。列は `session_id, month, project, asks, questions, multi_select, unparsed, with_rec, took_rec, other_option, free_text`。project は `projects_dir` 直下のディレクトリ名で、手元のパスの名前を含むので、台帳は権限 600 で書く
- 更新の仕方: (session_id, month) で upsert する
  - 記録が今あれば数え直した行で置き換える
  - 壊れた行を 1 行でも含む session は、台帳に既にある行（その session のどの月も）を置き換えず、stderr に警告を出す。答えの行だけが壊れると、質問数は同じまま分類だけが unparsed に変わるため。台帳にまだ無い session は、読めた分を記録して警告を出す（記録が消えると何も残らないため）
  - 数え直した questions が台帳の値より少ないときも、台帳の行を残して stderr に警告を出す（session の記録は伸びるだけなので、減ったのは読み取りが不完全だったため）
  - 記録が消えた session の行は残す
  - 行は (session_id, month) の順に並べ、同じ入力なら同じバイト列にする
- 台帳が壊れている（ヘッダが違う、列の数が違う）ときは exit 1 で止め、台帳を書き換えない
- 集計: `summary` の見出しに「dev-crew を使った session 全体の質問（skill の実行中に限らない）」と書く。台帳を month ごとに集計し、session 数・質問数・multi_select・unparsed・with_rec・took_rec・推奨どおりの割合（% 整数、with_rec が 0 なら `-`）・free_text を出す

### Risk Interview (BLOCK only)
(none: Risk 20 PASS)

## Context & Dependencies

### Reference Documents
- docs/NEXT.md「次の一手」P1。docs/research/priorities-2026-12.md §4 P1
- CONSTITUTION 原則 6（決定論的プロセス保証）。数え方は LLM に任せず、機械で再現できる形にする
- docs/cycles/20260910_1312_retro-insight-ledger.md - 一度報告した数が再現できなかったので、集計をスクリプトにした。今回も、使い捨ての計測との差を session ごとに説明する

### Dependent Features
- leak-guard.sh → leak-guard.py: 入口 sh + Python 本体の同形

### Related Issues/PRs
- (none)

## Recall

### docs/cycles/20260910_1312_retro-insight-ledger.md
- **何が起きたか**: 報告した集計（382 件）が再現できず、スクリプト化した。53 TC が通っても、部分的に正しい出力は素通りし、変異注入で 11 件を塞いだ。入力の repo が計測中に動き、622 → 628 になった
- **当時の前提**: 期待値をスクリプトの出力から作ってよい / 入力は止まっている
- **今回も同じ前提か**: No。期待値は fixture から手で決める（Test List の冒頭）。実データの入力（session の記録）は計測中も伸びるので、使い捨ての計測との差は session ごとに分けて説明する（AC-6）。変異は 11 種を当てる

### docs/cycles/20261028_1047_review-fixer-location-check.md・20261027_1750_sync-plan-completion-marker.md・20260913_0059_runner-admission-snapshot.md・20260916_1634_shrink-runner-remove-nesting.md
- 共変更（CHANGELOG・STATUS）の候補として挙がった。今回の対象（session の記録の読み取りと台帳）に直接つながる失敗は無い

## 受け入れ条件

- AC-1: dev-crew の skill を使った session だけが、重複を除いた質問の数と答えの種類（推奨どおり / 別の選択肢 / 自由記述 / 複数選択 / 解析不能）とともに、質問した月ごとに台帳に記録される
  - 確かめ方: テスト TC-01, TC-02, TC-03, TC-04, TC-05, TC-12, TC-15, TC-17
- AC-2: 何度流しても台帳は重複せず、記録が消えた session の行は残り、伸びた session の行は数え直され、件数が減る読み取りでは既存の行が残る
  - 確かめ方: テスト TC-07, TC-08, TC-09, TC-16
- AC-3: 台帳に質問文・選択肢・答えの中身が入らず、台帳の権限は 600 になる
  - 確かめ方: テスト TC-10, TC-14
- AC-4: 壊れた行・壊れた台帳・使い方の誤りで台帳を壊さず、使い方の誤りは exit 2、壊れた台帳は exit 1 になる
  - 確かめ方: テスト TC-06, TC-13, TC-18
- AC-5: 台帳から月ごとの集計が出て、推奨どおりの割合の分母に解析不能が入らない
  - 確かめ方: テスト TC-11
- AC-6: 実データで流した結果を、使い捨ての計測と session ごとに突き合わせ、差をすべて理由（重複・複数選択・計測後に増えた session）で説明できる
  - 確かめ方: 人が確認（Verification の突き合わせの出力を見る）

## Test List

`tests/test-decision-ledger.sh`（新規）。fixture は mktemp の projects_dir に printf で JSONL を書く。tool_result の本文は実データの形（`Your questions have been answered: "<質問>"="<答え>". You can now continue ...`）に揃える。台帳は `--ledger` で mktemp の下に置く。期待値は fixture から手で決めた数で、スクリプトの出力から作らない。

### TODO
(TC-01〜TC-18 は RED で作成し WIP へ移した)

### WIP
(none)

### DISCOVERED
- [x] (architect 観察) 新規の入口 sh は `scripts/decision-ledger.sh` だが、同形の手本 leak-guard.sh / .py は `scripts/gates/` にある（`scripts/` 直下には retro-insight-ledger.sh 等の同種の集計スクリプトがある）。配置は plan のとおり `scripts/` 直下で問題なし。「同じ形」は sh→py の呼び出し構造の意味と読むこと → 起票しない（観察のみ。配置は plan のとおり）
- [x] (architect 観察) tests/test-*.sh は現在 124 本。本 cycle で 125 になる。docs/STATUS.md の Test Scripts 数の更新は Files に含まれている。tests/ に 122/124 を固定するものは無い（grep 実測）が、GREEN 後に `grep -rn '124' tests/` を再度流すこと → 起票しない（GREEN 後に PdM が `grep -rn -E '\b12[45]\b' tests/*.sh` を流し該当なし。full suite は 125 本で PASS。STATUS に Test Scripts 125 を書いた）

### DONE
- [x] TC-01: Given dev-crew:spec を Skill で呼んだ session に、2 問の AskUserQuestion が 1 回あり、1 問目は推奨どおり、2 問目は自由記述で答えた（2 問とも推奨付き）, When record, Then 台帳にその session の行が 1 つあり asks=1 questions=2 with_rec=2 took_rec=1 free_text=1
- [x] TC-02: Given dev-crew の skill を使っていない session（AskUserQuestion はある）, When record, Then 台帳に行が無い。`<command-name>/dev-crew:orchestrate</command-name>` だけで使った session は記録される
- [x] TC-03: Given `isSidechain: true` の行にある AskUserQuestion と、projects_dir の 2 階層下の jsonl, When record, Then どちらも数えない
- [x] TC-04: Given 推奨の label が `(推奨)` の質問、推奨の無い質問、推奨でない選択肢を選んだ推奨付きの質問, When record, Then with_rec・took_rec・other_option が手で決めた値になる（推奨の無い質問は with_rec に入らない）
- [x] TC-05: Given tool_result が無い AskUserQuestion と、拒否された AskUserQuestion（本文に `"<質問>"="` が無い）, When record, Then unparsed に数え、with_rec に入れない
- [x] TC-06: Given 壊れた JSON の行を含む session, When record, Then exit 0 で残りの行を数え、stderr に飛ばした行数を出す
- [x] TC-07: Given 同じ projects_dir, When record を 2 回流す, Then 台帳が 1 回目とバイト単位で同じ
- [x] TC-08: Given 記録済みの session に AskUserQuestion を 1 回足す, When record, Then その行の asks が増え、行は重複しない
- [x] TC-09: Given 記録済みの session のファイルを消す, When record, Then その行が台帳に残る
- [x] TC-10: Given 質問文・label・自由記述の答えに目印の文字列を入れた session, When record, Then 台帳にどの目印も無い
- [x] TC-11: Given 11 月と 12 月の行がある台帳（12 月は unparsed を含み、別の月は with_rec が 0）, When summary, Then 月ごとの session 数・質問数・推奨どおりの割合が手で決めた値になり、割合の分母に unparsed が入らず、with_rec が 0 の月は `-`
- [x] TC-12: Given 同じ tool_use の id の AskUserQuestion が 1 つの session に 2 回記録されている（同じ入力の組と、入力が違う組）, When record, Then どちらも最初の 1 回だけ数え、入力が違う組は stderr に警告が出る
- [x] TC-13: Given 不明なサブコマンド、存在しない projects_dir, When 流す, Then それぞれ exit 2 で、台帳は作られない
- [x] TC-14: Given `--ledger` を付けず `XDG_DATA_HOME` を mktemp に向ける, When record, Then `$XDG_DATA_HOME/dev-crew/decision-ledger.tsv` ができ、権限が 600
- [x] TC-15: Given 推奨付きの複数選択の質問で、答えが 2 つの label を `, ` でつないだもの、答えの無いもの, When record, Then 前者は multi_select=1 で with_rec・took_rec・free_text に入らず、後者は unparsed=1
- [x] TC-16: Given 台帳に記録済みの session があり、その記録に壊れた行が入った。(a) 答えの行が壊れて質問数は同じ (b) 新しい質問が足されて質問数は増えたが、別の行が壊れている (c) 壊れた行は無いが読める質問数が減った, When record, Then (a)(b)(c) とも台帳の行は前の値のまま残り、stderr に警告が出る。台帳に無い session で壊れた行があるものは、読めた分が記録される
- [x] TC-17: Given 1 つの session に、トップレベルの timestamp が 2026-11-30T23:59Z の行と 2026-12-01T00:01Z の行にある AskUserQuestion と、トップレベルに timestamp の無い行の AskUserQuestion（実データと同じ入れ子: timestamp は行に、tool_use は message.content の中に置く）, When record, Then (session, 2026-11)・(session, 2026-12)・(session, unknown) の 3 行に分かれる
- [x] TC-18: Given ヘッダの違う台帳と、ヘッダは正しいが列の数が違う行を含む台帳, When record, Then どちらも exit 1 で、台帳がバイト単位で変わらない
- [x] TC-R1: tests/test-decision-ledger.sh::TC-R1 不正な UTF-8 の行は壊れた行に数え、既存行を残す（REVIEW で追加）
- [x] TC-R2: tests/test-decision-ledger.sh::TC-R2 自由記述の中の `"Q2"="..."` を別の質問の答えに取らない（REVIEW で追加）
- [x] TC-R3: tests/test-decision-ledger.sh::TC-R3 タブを含む project 名でも台帳を読み戻せる（REVIEW で追加）
- [x] TC-R4: tests/test-decision-ledger.sh::TC-R4 閉じタグの無い command-name では dev-crew の session としない（REVIEW で追加）
- [x] TC-R5: tests/test-decision-ledger.sh::TC-R5 文字列でない tool ID は壊れた行に数え、record を止めない（REVIEW で追加）
- [x] TC-R6: tests/test-decision-ledger.sh::TC-R6 答えの後に `selected preview:` のブロックが付いても次の質問の答えを拾う（REVIEW で追加。TC-R2 の直しが実データで起こした退行の固定）

### 変異で確かめること（REFACTOR 後）

- dev-crew の判定を外す → TC-02 が落ちる
- isSidechain の除外を外す → TC-03 が落ちる
- tool_use の id の重複除去を外す → TC-12 が落ちる
- 複数選択を単一選択と同じに扱う → TC-15 が落ちる
- upsert を追記にする → TC-07・TC-08 が落ちる
- 消えた session の行を捨てる → TC-09 が落ちる
- 件数が減っても置き換える → TC-16 (c) が落ちる
- 壊れた行のある session も置き換える → TC-16 (a)(b) が落ちる
- 答えの有無より先に複数選択を判定する → TC-15 が落ちる
- 月を session の最後の timestamp で決める → TC-17 が落ちる
- 割合の分母に unparsed を入れる → TC-11 が落ちる

## Implementation Notes

### Goal
2026-12-03 の優先順位見直しで P1「測る」を先頭にした（docs/NEXT.md、docs/research/priorities-2026-12.md）。人間の判断点（AskUserQuestion）の件数と、推奨どおりに答えた割合を、session の記録が消える前に機械で数えて repo の外の台帳（TSV）に残す。

### Background
2026-12-04 に使い捨てのスクリプトで 1 回だけ数えた（12 プロジェクト、dev-crew を使った session 25 件、AskUserQuestion 427 問）。推奨の付いた質問 348 問のうち 281 問（81%）が推奨どおりの答えだった。session の記録（`~/.claude/projects/*/*.jsonl`）は 2026-11-02 より前が残っておらず、30 日ほどで消える。1 か月で約 2.3GB。

使い捨ての計測には欠陥があった（承認前の plan review で判明）。同じ tool ID の AskUserQuestion が重複して記録されている組が 12 組（重複分 15 問）あり、そのまま数えていた。複数選択の質問（19 問）は自由記述として数えていた。数え方をスクリプトにして、この欠陥を固めたうえで再現できるようにする。

cycle doc と CHANGELOG は残るが、session の記録は消える。続けて測るには、消える前に件数を書き出す必要がある。

ユーザー決定（2026-12-04）:
- 件数だけを repo の外の台帳（TSV）に残す。質問と答えの中身は保存しない
- 流すのは手で。仕組み（Block 0 の通知、hook）に組み込むのは、数字を何回か使って役に立ってから
- 待ち時間（承認まで待った時間）は数えない。離席や別作業が混じり、検討時間と読めないため

### Design Approach
- Python は標準ライブラリだけ。JSONL の壊れた行は飛ばし、session ごとの飛ばした行数を stderr に出す。読めないファイルは飛ばして stderr に出す
- 書き込みは台帳 1 ファイルだけ。同じディレクトリの一時ファイルに書いてから置き換える（途中で止まっても台帳を壊さない）。台帳のディレクトリが無ければ作る
- 台帳には数と月と ID と project のディレクトリ名だけを書く。質問文・選択肢・答えは書かない
- `record` は stdout に「記録した行数（新規 N / 更新 M / 減ったので残した K）、台帳の総行数」を出す
- 作る量の見積もり: decision-ledger.py 200 行前後、入口の sh 10 行、新しい TC 18 本、文書 3 か所

## Verification

**Real-path invocation を最低 1 件含めること** (rules/integration-verification.md)。

```bash
bash run-tests.sh tests/test-decision-ledger.sh
LEDGER=$(mktemp -d)/decision-ledger.tsv
bash scripts/decision-ledger.sh record --ledger "$LEDGER"
bash scripts/decision-ledger.sh summary --ledger "$LEDGER"
stat -f '%Lp' "$LEDGER"
bash run-tests.sh
```

突き合わせ（repo の外、scratchpad で行う）: 台帳を session ID ごとに足し合わせ、使い捨ての計測（`sessions.json`・`questions.json`）の session ごとの ask 数・質問数・答えの種類の数と比べる。差を「同じ id の重複」「複数選択」「計測の後に増えた ask・session」「片側にだけある session」に分けて数え、説明できない差が 0 であることを確かめる。使い捨ての計測の分類が誤っていた部分（複数選択を自由記述にしていた）は、旧結果との一致ではなく、新しい規則での正しさを代表例 5 件で目で確かめる。

Evidence: (orchestrate が自動記入)

## Progress Log

### 2026-12-04 14:34 - KICKOFF
- Cycle doc created
- Scope definition ready
- Phase completed

### 2026-12-04 14:34 - Plan Review (pre-approval)
- codex_session_id: 01a23f0a-6696-7ac0-9d69-6466f1de508f
- review_attempts:
  - {started: 12:08, completed: 12:12, verdict: 失敗（ネットワーク）}
  - {started: 12:12, completed: 12:15, verdict: BLOCK}
  - {started: 12:16, completed: 12:17, verdict: BLOCK}
- findings 要約: attempt 0（12:08）は Codex がネットワークの再接続に失敗し、結果なし。attempt 1（BLOCK 3 / 重要 4 / 軽微 2 / 削除 2）: 同じ tool ID の重複 → id で重複除去 / 複数選択が自由記述に化ける → multi_select 列 / 不完全な読み取りで正しい件数を上書き → 減ったら残す / 旧計測との照合を session 単位に / 月を last_date で決めると移る → 質問した月の行に分ける / review サブコマンドの未知の形式 → 範囲から外す（削除提案も同じ） / 割合の分母から unparsed を外す / label 順の変異は無効 → 削除 / 台帳の権限 600。attempt 2（BLOCK 2 / 重要 3 / 軽微 2）: timestamp は tool_use でなく行のトップレベル → 明記し TC-17 を実データの入れ子に / 減少の検査だけでは分類の上書きを防げない → 壊れた行のある session は既存行を置き換えない（TC-16 を 3 通りに） / 照合に答えの種類も含め、旧計測の誤りは代表例で確認 / 答えの無い複数選択は unparsed を先に / summary に「session 全体の質問」と明記 / TC-18 に列数違い / 同じ id で入力が違うときは警告。レビュー後の変更: attempt 2 の指摘をすべて反映した（再レビューは 1 回までのため、承認提示文で差分を示す）
- unresolved_blocks: なし（attempt 2 の BLOCK 2 件は反映済み。反映後の版は再レビューしていないので、承認提示文で差分を示し、人間の承認で override とする）
- plan_presented: 2026-12-04 12:30
- reviewed_plan_hash: cfd63aced1c0a6b0cf0b1ed6034883cc256ad82689b68d8946f2a8fa8d5335fe
- override: attempt 2 の BLOCK 2 件を反映した版を、再レビューなしで承認に出す（承認提示文に差分を示す）
- verdict: BLOCK-overridden
- hash 一次照合: plan 実 hash と Record 記載値が一致（正準アルゴリズムで再計算）
- Phase completed

### 2026-12-04 14:34 - SYNC-PLAN
- Cycle doc generated from plan (Test List 18 items, Plan Review Record transferred)
- Phase completed

### 2026-12-04 14:35 - ARCHITECT
- Design Review Gate: PASS
  - Scope: In Scope 5 項目は具体的、Files to Change 6 (<= 10)、YAGNI 違反なし（review 集計・待ち時間・hook 組み込みは Out of Scope に明示）
  - Architecture: 入口 sh + Python 本体は scripts/gates/leak-guard.sh/.py と同形。scripts/ 直下に retro-insight-ledger.sh 等の同種あり。`decision-ledger` の既存参照は tests/ skills/ rules/ に 0 件（実測）、python3 は 3.14.7 で利用可
  - Test List: 18 件、正常系・境界（月またぎ、timestamp 無し、減少、列数違い）・異常系（壊れた行、壊れた台帳、使い方の誤り）を網羅。期待値は fixture から手で決める方針、変異 11 種に対応する TC あり
  - Risk: 20 (PASS) と変更内容（新規スクリプトのみ、書き込みは repo 外の台帳）が整合
- Post-Transfer Verification: 転記欠落なし
  - frontmatter: feature / test_count 18 (= Test List 18 件) / codex_session_id / plan_file / risk_level が plan と一致
  - Scope・Files・Ambiguity Resolution・AC-1〜6・Test List TC-01〜18・変異一覧・Verification・Recall・実測した数・止める基準が plan と一致（本文の差分なし）
  - Plan Review (pre-approval) entry: codex_session_id・review_attempts 3 件・findings 要約・unresolved_blocks・plan_presented・reviewed_plan_hash・override・verdict が転記済み
  - `bash scripts/gates/pre-red-gate.sh docs/cycles/20261204_1434_decision-ledger.md` を実走: PASS (rc=0)
  - scope 実質変更: なし（再承認不要）
  - 観察のみ: 2 件を DISCOVERED に記録（配置の読み方、Test Scripts 数 124→125）
- pre_review.verdict: PASS
- Phase completed

### Phase: SYNC-PLAN - Completed at 14:36
**Artifacts**: Cycle doc 生成、Test List 18 件（TC-01〜TC-18）
**Decisions**: architecture=入口 sh + Python 本体（leak-guard と同形）、台帳は repo の外で (session_id, month) upsert、test strategy=mktemp の projects_dir に JSONL fixture、期待値は手で決める
**Pre-Review**: verdict=PASS、issues=観察のみ 2 件（DISCOVERED）
**Next Phase Input**: Test List items TC-01 ~ TC-18
- Phase completed

### 2026-12-04 14:36 - PRE-RED GATE
- pre-red-gate: PASS

### 2026-12-04 14:40 - RED
- 作ったファイル: tests/test-decision-ledger.sh（TC-01〜TC-18、18 本。実装 scripts/decision-ledger.sh / .py は未作成）
- RED の実測: `bash run-tests.sh tests/test-decision-ledger.sh` は rc=1。`bash tests/test-decision-ledger.sh` は 0 passed / 18 failed（全 TC が FAIL）
- 契約の文言を固定した: 呼び方・既定パス、台帳のヘッダと列、record の stdout（`recorded: new N / updated M / kept K; ledger rows T`）、`WARN: ` / `ERROR: ` の 3 種の警告文、exit 2（使い方の誤り）と exit 1（壊れた台帳）、summary の 1・2 行目。テスト先頭コメントにも同じ内容を書いた
- 注意: 推奨の無い質問が other_option / free_text に数えられるかは契約が曖昧なので、TC-04 では推奨付きの質問だけで other_option を固定し、推奨なしの質問は with_rec・took_rec・questions・unparsed だけを固定した
- Phase completed

### Phase: RED - Completed at 14:41
**Artifacts**: tests/test-decision-ledger.sh
**Decisions**: TC 18 本、全 FAIL（PdM が `bash run-tests.sh tests/test-decision-ledger.sh` で rc=1 を再確認）。推奨の無い質問の other_option / free_text は Ambiguity Resolution のとおり数える（「推奨でない label → other_option」「どの label でもない → free_text」は推奨の有無を問わない。with_rec に入るのは推奨付きだけ）
**Next Phase Input**: test file on disk、scripts/decision-ledger.sh と scripts/decision-ledger.py を作って通す
- Phase completed

### 2026-12-04 14:42 - GREEN
- 作ったファイル: scripts/decision-ledger.sh（17 行、入口）、scripts/decision-ledger.py（331 行、標準ライブラリのみ）。テストは変更していない
- テストの実測: `bash tests/test-decision-ledger.sh` は 18 passed / 0 failed（TC-01〜TC-18）。`bash run-tests.sh tests/test-decision-ledger.sh` は PASS 1 / FAIL 0。実データ（~/.claude/projects、~/.local/share）には record を流していない
- 判断したこと: record の stdout の new / updated / kept は行数で数える（kept は残した台帳の行数）。updated は台帳に既にあって数え直しで置き換えた行（値が同じでも数える）。壊れた行のある session と、読める質問数が減った session は、台帳にその session の行がある場合だけ全行を残す。2 つの jsonl が同じ session_id を持つ場合は考慮していない（後に処理した方が上書き）。summary で台帳が無いときは exit 2。実行権限は付けていない（既存の scripts/*.sh に合わせて bash 経由）
- Phase completed

### Phase: GREEN - Completed at 14:43
**Artifacts**: scripts/decision-ledger.sh, scripts/decision-ledger.py。PdM が CHANGELOG `[Unreleased]`・docs/NEXT.md の P1・docs/STATUS.md を更新（In Scope 4・5）
**Decisions**: 18/18 tests passing（PdM が `bash run-tests.sh tests/test-decision-ledger.sh` rc=0 を再確認）。テスト本数を固定する既存の契約は無い（`grep -rn -E '\b12[45]\b' tests/*.sh` で該当なし）。変更ファイルは Files to Change の 6 件と Cycle doc だけ
**Next Phase Input**: source files on disk、REFACTOR の後に変異 11 種を当てる
- Phase completed

### 2026-12-04 14:44 - REFACTOR
- チェックリスト: 重複（HOME の解決 2 か所 → `home_dir()`、`<command-name>/dev-crew:` 2 か所 → `COMMAND_MARKER`）、定数化（summary の列 → `SUMMARY_COLUMNS`）。未使用 import なし、関数の分割・命名は変更不要
- Verification Gate: `python3 -I -m py_compile` OK、`bash -n scripts/decision-ledger.sh` OK（shellcheck・pyflakes は手元に無い）、`bash run-tests.sh tests/test-decision-ledger.sh` PASS 1 / FAIL 0。py_compile が作った scripts/__pycache__ は消した
- 変異 11 種（scratchpad の使い捨てスクリプトで 1 つずつ当て、毎回バックアップから cp で戻した。最後に cmp で元と同一を確認）: すべて検出。M1 dev-crew 判定→TC-02、M2 isSidechain→TC-03、M3 id の重複除去→TC-12、M4 複数選択→TC-15、M5 upsert を追記に→TC-07・TC-08、M6 消えた行を捨てる→TC-09（TC-16 も）、M7 減っても置き換える→TC-16、M8 壊れた行でも置き換える→TC-16、M9 複数選択を答えより先に→TC-15、M10 月を最後の timestamp で→TC-17、M11 分母に unparsed→TC-11
- Phase completed

### 2026-12-04 14:45 - VERIFY
- 実データで実走（台帳は既定の場所でなく scratchpad の一時ファイル）: `record` は rc=0、stdout `recorded: new 30 / updated 0 / kept 0; ledger rows 30`、警告 0 行。権限 600。2 回目の `record` は `new 0 / updated 30 / kept 0; ledger rows 30`（重複しない）
- `summary`: 2026-10 2 session / 45 問 / 推奨どおり 62%、2026-11 21 / 272 / 82%、2026-12 6 / 76 / 90%、unknown 1 / 1。月は質問した日で分かれる（10 月に始めた session の質問が 10 月に入る）
- 使い捨ての計測（今朝、最後の質問 2026-12-04T01:01Z）との突き合わせ（scratchpad の compare.py。ledger とは別に生の JSONL を読み直して数えた）: 質問 427 → 394。差はすべて説明できた: (1) session 1 件（14 ask / 23 問）は今朝の計測の後に 30 日の自動削除でファイルが消えた（この台帳が防ぎたい損失そのもの） (2) 同じ tool_use の id の重複 15 問（6 session） (3) 計測の後の質問 5 問（3 session）。427 − 23 − 15 + 5 = 394。残り 16 session は ask 数・質問数が一致
- 答えの種類: 複数選択 19 問（plan review の実測 19 と一致）。今朝の計測はこれを自由記述に数えていた。代表 5 件を構造で確かめた（どれも答えは label を `, ` でつないだもので、label 以外の文字列は無い）→ 新しい規則（multi_select）が正しい。other_option・free_text は推奨の無い質問も数えるので、今朝の分類（推奨なし 53 を別にしていた）より増える
- Phase completed

### Phase: REFACTOR - Completed at 14:47
**Artifacts**: scripts/decision-ledger.py（定数と helper の抽出）
**Decisions**: full suite `bash run-tests.sh` rc=0、PASS 125 / FAIL 0 / TOTAL 125（REVIEW の修正段階はこれと比べる）
**Next Phase Input**: source files on disk、敵対的レビュー 1 回
- Phase completed

### 2026-12-04 14:58 - REVIEW
- Codex review: 直す 5 / 人間に戻す 0 / 記録のみ 0
- 敵対的レビュー: Codex の新しいセッション（read-only）1 回、14:48〜14:50。結果は /tmp/dev-crew-review-20261204_1434/review.md。P1 2 件・P2 3 件。finding-in-diff.sh は 7 か所とも rc=0（diff の中）なので、全件を修正役の振り分けに渡した
- 直したもの: (1) 不正な UTF-8 を置換文字で読み、答えの行が壊れても既存行を unparsed で上書きした → 行ごとに厳密にデコードし、壊れた行に数える（TC-R1） (2) 自由記述の中の `"Q2"="A (Recommended)"` を Q2 の答えに取った → `"<質問文>"="` は直前が `: ` か `, ` のときだけ採る（TC-R2） (3) タブ・改行を含む project 名で台帳が読めなくなる → 書くときに空白へ置き換える（TC-R3） (4) 閉じタグの無い `<command-name>/dev-crew:` でも dev-crew と判定した → 閉じタグまで揃ったときだけ（TC-R4） (5) 文字列でない tool ID で TypeError になり record 全体が止まる → 壊れた行に数えて飛ばす（TC-R5）。(3)(5) は通常の入力形式の外だが、台帳が読めなくなる・record 全体が止まる実害が具体的で、直し方が一意のため直すにした（修正役の判断）
- PdM の実データでの再確認で退行を 1 件見つけた: (2) の最初の直し（直前が `", ` のときだけ）では、答えの後に `selected preview:` の複数行のブロックが付き、次の質問の前が `), ` になる実データの形を拾えず、1 session の推奨どおりの答え 1 件が unparsed になった。修正役に戻して条件を `: ` か `, ` に緩め、TC-R6 で固定した。直した後、実データの台帳は修正前（14:45 の VERIFY）と全行一致（違いは、その後に dev-crew を使い始めた session 1 件の新しい行だけ）
- 修正前の実装で TC-R1〜R6 が FAIL することを修正役が実測した。修正後: `bash tests/test-decision-ledger.sh` 24 passed / 0 failed、full suite `bash run-tests.sh` PASS 125 / FAIL 0 / TOTAL 125（REFACTOR 時と同じ）。未追跡ファイルは修正の前後で同じ。scripts/__pycache__ なし
- 残る限界（記録のみにもしない、仕様上の限界）: 自由記述の中に `, "Q2"="..."` まで偽装した文字列があれば区別できない。答えの本文の形式に区切りの規則が無いため
- 再レビューはしない（1 回で止める）
- Phase completed

### Phase: REVIEW - Completed at 14:58
**Artifacts**: /tmp/dev-crew-review-20261204_1434/review.md（Codex の出力）
**Decisions**: 直す=5, 人間に戻す=0, 記録のみ=0。PdM の実データ確認で見つけた退行 1 件も直した（TC-R6）
**Next Phase Input**: all tests passing, ready to commit
- Phase completed

### 2026-12-04 16:22 - COMMIT
- COMMIT 前の判断点: 変更箇所の md を見せ、ユーザーが commit と PR を承認。既定の台帳への最初の record もこのブランチで流すと決定し、`recorded: new 31 / updated 0 / kept 0; ledger rows 31`（~/.local/share/dev-crew/decision-ledger.tsv、権限 600）
- pre-commit-gate PASS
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

- **Failure**: REVIEW の指摘 2（自由記述の中の偽の答えを拾う）を、修正役は Codex の合成した再現だけを見て「前の答えを閉じた `", ` の直後だけ採る」と直した。合成 fixture のテストは全部通ったが、実データでは答えの後に `selected preview:` の複数行のブロックが付き、次の質問の前が `), ` になる。1 session の推奨どおりの答えが unparsed に変わる退行になった。修正役の報告にも full suite にも出ず、PdM が実データを一時台帳に流して修正前の台帳と diff を取って初めて見つかった
- **Final fix**: 条件を「直前が `: ` か `, `」に緩め、実データと同じ形の fixture で TC-R6 を足した。直した後、実データの台帳が修正前と全行一致することを確かめた
- **Insight**: 実データの記録を読む処理の REVIEW の直しは、合成の再現で閉じない。直した後に実データへ流し、直す前の出力と行単位で diff を取ってから REVIEW を閉じる。差が出た行は、直しの狙いどおりか退行かを 1 件ずつ原文で確かめる

### Insight 2

- **Failure**: 承認前の計測（使い捨てのスクリプト）で出した数（427 問、推奨どおり 81%）をユーザーへの報告と plan の Context に書いた。plan review で、同じ tool ID の重複（15 問）と、複数選択を自由記述に数えていたこと（19 問）が実データから見つかった。plan にも「月は tool_use の timestamp」と書いたが、実データでは timestamp は行のトップレベルにあり、再レビューで BLOCK になった
- **Final fix**: plan に欠陥を明記し、スクリプトで重複除去・複数選択・行の timestamp を固定した。Verification で、今朝の数と session ごとに突き合わせ、差（自動削除 23、重複 15、計測後 5）をすべて説明した
- **Insight**: 使い捨てのスクリプトで数えた数を人に報告する前に、入力の形の前提（ID の重複、選択の形式、フィールドの置き場所）を生データの数件で確かめる。plan にデータ形式のフィールドの場所を書くときも、実データに grep か python を当ててから書く

### 想起漏れ

- **設問**: 今回の手戻りは、過去のどの cycle doc を最初に読んでいれば防げたか
- **回答**: docs/cycles/20260910_1312_retro-insight-ledger.md, docs/cycles/20261119_1323_acceptance-criteria-check.md

## Codify Decisions

### Insight 1
- **Decision**: codified
- **Destination**: rule
- **Tier**: cycle-scoped
- **Reason**: rules/integration-verification.md の「判定・検証系 script の導入 cycle は新機構を実走する」（20260903_1130 #4、20261119_1323 #1）と同じ「合成 fixture では出ない実データの形」の系統。既存の条項は導入時（RED の前と Verification）の実走だけを求めていて、REVIEW の直しの後は対象外だった。その条項に統合する。実データの記録を読む処理で REVIEW の直しを入れたら、実データへ流し、直す前の出力と行単位で diff を取ってから REVIEW を閉じる。差が出た行は、直しの狙いどおりか退行かを原文で 1 件ずつ確かめる。実データは repo の外にあるので、検査やテストには落とせない（P3 の順で文書になる）
- **Decided**: 2026-12-07 11:05

### Insight 2
- **Decision**: codified
- **Destination**: rule
- **Tier**: cycle-scoped
- **Reason**: 初出。使い捨てのスクリプトで数えた数を人に報告し、plan に書いたあとで、入力の形の前提（ID の重複、複数選択の形、timestamp の置き場所）が実データと違っていた。承認前の plan review が止めたが、誤った数はすでに人に渡っていた。rules/plan-discipline.md に足す。数を人に報告する前と、plan にデータ形式のフィールドの場所を書く前に、生データの数件に grep か python を当てて形を確かめる
- **Decided**: 2026-12-07 11:05
