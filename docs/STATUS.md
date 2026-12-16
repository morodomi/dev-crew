# dev-crew Status

Last updated: 2026-12-16

## Completed (Recent)

| Date | Cycle | Type |
|------|-------|------|
| 2026-12-16 | 20261215_2333: r1-agent-eval (R1、#330。`scripts/eval-agent.sh` を足し、事故のセットの直す前の版と不具合の 1 行を `claude -p` に渡して直させ、見せていない直した版のテストで採点する。条件は事故の当時の dev-crew の文面あり/なし（今の文面には答えが入っている）。without はファイルを残して自動の読み込みだけを止める（消すと repo のテストが without でだけ落ちた）。作業ツリーは履歴の無い書き出し、Claude Code の sandbox と sandbox-exec で書き込みと答えの読み取りを閉じる。3 件 × 2 条件を 1 回ずつ流し、結果は条件で変わらず（1 直った・2 直らず）、費用は文面ありが 3 割多い、合計 6.58 ドル。直らずの 2 件は隠したテストが当時の書式・文言まで固定していた。FAIL の行の照合を lib に移した。承認前の Codex plan review は 2 回 BLOCK（override）。TC 17 件（test-eval-agent.sh の TC は 16 本、TC-10 は eval-replay のテスト）、変異 4 つ検出、敵対的レビューは直す 8・記録のみ 1、full suite 129 本) | feat |
| 2026-12-13 | 20261213_2307: r2b-fail-before-fix (#320 の R2b。`scripts/gates/fail-before-fix.sh` を足し、pre-commit-gate の検査 5 として、変えた `tests/test-*.sh` を直す前の版（main との merge-base に重ねたもの）と今の版で流し、直す前に落ちて今は通ることを確かめる。`.claude/dev-crew.json` の `"fail_before_fix": true` で有効にした repo だけ（dev-crew）。落ちるテストを足さない cycle は対象外の理由で通す。eval-replay と clone の作り方を lib で共有。PRE-RED GATE の記録の読み取りの穴 4 つも同じ関数でふさいだ。この cycle 自身を有効にした gate に通した。承認前の Codex plan review は 2 回 BLOCK（override）、敵対的レビューは直す 5・記録のみ 1。R2 はこれで終わり) | feat |
| 2026-12-10 | 20261210_1047: r2a2b-entry-docs-optional-delegation (#320 の R2a-2b。入口の文書と導入先に配るテンプレート（AGENTS・CLAUDE・README・workflow・architecture・skill-map・spec と onboard のテンプレート・sync-plan と architect の定義・doc-mutations）を「委譲は任意、sync-plan と architect は任意」にそろえた。テストは変えずに通る。onboard の更新チェックは旧い Workflow 行に上書きを提案する。承認した plan を cycle 専用のパスに写した。R2a はこれで終わり) | refactor |
| 2026-12-09 | 20261209_1340: r2a2a-orchestrate-optional-delegation (#320 の R2a-2a。orchestrate の委譲を任意にし、PdM が Cycle doc・テスト・実装を直接書いてよいことにした。委譲の Task の形と順は「委譲するとき」として残し、順序を固定するテストはそのまま通る。義務の文面を固定する TC-01〜03・06・25 は外した。再開は Progress Log の完了記録から。この cycle 自身を PdM の直接実行で回した。書き換えた /orchestrate は、最初の起動では古い本文が読み込まれ、時間を置いた再起動で新しい本文になり、COMMIT から再開することを確かめた) | refactor |
| 2026-12-09 | 20261209_1110: r2a1-gate-no-sync-plan (#320 の R2a-1。pre-red-gate が sync-plan の実行を求めない。転記は PdM が書いてもよい。旧形式は 20260717 より前の Cycle doc だけ、コードブロックの中は数えない。plan_file のシンボリックリンクを拒む。commit の 4 フェーズの完了記録の要求を外した。外した検査は語の有無だけを見ていて sync-plan の実行を強制できていなかった。軽い流れで、sync-plan を使わずに作った記録の doc を直した gate に通した。承認前レビューは 2 回 BLOCK で設計を簡素化（override）、敵対的レビューは直す 2・記録のみ 2) | fix |
| 2026-12-09 | 20261208_2346: p4-incident-replay (P4。事故のセット `docs/evals/incidents.tsv`（導入先から来た不具合 4 件、リリース後の手直し 4 件）と、過去の commit に再生する `scripts/eval-replay.sh` を追加。commit ごとに履歴付きの clone を作り、直した commit のテストを直す前の版に当てて 発火 / 発火せず / 判定できない / 対象外 に分ける。`--check` は新しい検査を直す前・直した後・今の版で流し、rc 1 だけを発火とする（`--expect-out` で出力も求める）。実物は 7 件発火・1 件対象外。承認前の Codex plan review は 2 回 BLOCK（2 回目の 3 件は人間の override）、実装後の敵対的レビューは直す 8（P1 2 件）を TC-14〜21 付きで直した。レビュー役・モデルの採点は未着手) | feat |
| 2026-12-08 | 20261208_1643: p3-codify-destination-order (P3。codify-insight が 2 回以上再発した insight を自動で rule に送っていたのを、落とし先の順（① 検査 → ② lint → ③ テスト → ④ 文書）に変えた。既存の条項があるのに再発したものには文面を足さず、機械が止めていたら no-codify、止められる段があれば deferred、どちらでもなければ統合。新しい検査は、材料 5 件に実害の根拠が無かったので作っていない。TC-29a〜c を足し、変異 12 種をすべて検出（うち 5 種は敵対的レビューが見つけた見逃しを直した後に足した）。軽い流れ) | docs |
| 2026-12-04 | 20261204_1718: p2-light-code (P2 の 2 回目。#270 の 1 つ目（REVIEW の契約の重複）を軽い流れで流した。test-codex-session-isolation の TC-04・08・09 と test-codex-delegation-interface の TC-07・10 を外し、test-adversarial-review.sh に一本化。外す前後で変異 6 種を比べ、すべて検出のまま。敵対的レビューが 7 つ目（理由の文の矛盾）を見つけ、人間に戻して TC-09e に 1 行足した。承認から REVIEW まで約 6 分、subagent 0、Codex 1 回。#270 の 2 つ目は #297 の後で意味が無くなった) | refactor |
| 2026-12-04 | 20261204_1638: p2-light-batch (P2 の最初の試し。低リスクの文書の手直し 5 件（#286・#282・#261・#257・test-patterns の終了コードの条項）を、承認前の Codex plan review・sync-plan・architect・pre-red-gate・worker 委譲を外した軽い流れで流した。承認から REVIEW 完了まで約 9 分（前の cycle は約 26 分）、subagent 0、Codex 1 回。ただし前の cycle はコード、今回は文書で、そのまま比べられない。逆向き契約の見落としで full suite の 1 回目に 1 本落ちた（条項を読む工程も外したため）。REVIEW（Codex、直す 1 / 人間に戻す 1）) | docs |
| 2026-12-04 | 20261204_1434: decision-ledger (P1 測る。dev-crew を使った session の AskUserQuestion を数え、件数だけを repo の外の台帳に (session, 月) ごとに残す `scripts/decision-ledger.sh`（入口）+ `decision-ledger.py`。session の記録は 30 日ほどで消えるため。同じ tool ID の重複を除き、複数選択と解析不能を分け、壊れた行や件数の減る読み取りでは既存の行を上書きしない。`summary` で月ごとの推奨どおりの割合を出す。手で流す。実データで今朝の使い捨ての計測と session ごとに突き合わせ、427 → 394 問の差をすべて説明した（自動削除で消えた session 1 件 23 問、同じ ID の重複 15 問、計測後の 5 問）。変異 11/11 検出。REVIEW（Codex、直す 5）で壊れた UTF-8 での上書き・自由記述内の偽の答え・タブ入りの project 名・閉じタグ無しの判定・型の壊れた ID を修正し、その直しが実データで起こした退行も TC-R6 で固定。Test Scripts 125) | feat |
| 2026-11-19 | 20261119_1323: acceptance-criteria-check (#277 の最小版。plan に受け入れ条件の節が無く、REVIEW の依頼文が読む先も無かった。`scripts/gates/plan-lint.sh` を足し、`## 受け入れ条件` の条件ごとに確かめ方（テスト / コマンド / 人が確認 / 未定）が 1 行あるか、テストの TC-ID が Test List に実在するかを見る。未定の条件は問いを並べて BLOCK し、人に返す。spec Step 7 の終わりで流し、pre-approve-gate も最後に呼ぶ。sync-plan が Cycle doc に転記する。REVIEW は Codex が利用上限で失敗し adversarial-reviewer が代行: 直す 7 / 人間に戻す 1 / 記録のみ 3（#304）。full suite 124 / 0、変異 8 種とも検出) | feat |
| 2026-11-19 | 20261118_2304: pre-red-gate-record (#295。v2.24.0 後も導入先の Cycle doc 18 件中 3 件にしか pre-red-gate の記録が無く、orchestrate の SKILL.md に gate の名前が無かった。pre-commit-gate に 4 番目の検査を足し、Progress Log の最後の `### ... - PRE-RED GATE` entry に `- pre-red-gate: PASS`（または人間の承認を書いた OVERRIDE）が無ければ BLOCK する。BLOCK の出力にその場で流せる `Run:` のコマンドを出す。SKILL.md の Block 2a に gate の呼び出しを書き、steps-*.md・commit SKILL.md・cycle テンプレートの書式を揃えた。変異 10/10 検出。REVIEW（Codex、直す 4）で `~~~` のコードブロック・空の理由 + 注記・C ロケールの全角空白・`Run:` のパスの展開を修正。#302 起票) | feat |
| 2026-11-12 | 20261112_1138: codify-landing (#223。codified と判定した insight が rules に書かれないまま残る問題を、rules の出典 `(<cycle_id> #N)` を逆リンクとして数える `scripts/codify-landing.sh` で検出する。orchestrate の Block 0 が未着地の件数を 1 行通知し、本体は tests/test-codify-landing.sh で未着地 0 件を固める。反映待ち 66 件は統合して 65 件を rules に書き、1 件を docs/codify-withdrawn.md に取り下げた。gate・hook の bash の教訓は新しい rules/shell-scripts.md（`**/*.sh`・`scripts/**`・`skills/**`）に置いた。rules は 657 → 735 行。REVIEW は Codex が利用上限で adversarial-reviewer が代行（直す 3 / 人間に戻す 1 → 直す / 記録のみ 6）) | feat |
| 2026-11-11 | 20261111_1730: codex-mode-removal (#297。導入先の Cycle doc 128 件で codex_mode の `full` が 0 件だったので、既定値を足さずに経路ごと消した。skills/orchestrate/steps-codex.md を削除し、Codex がある環境も steps-subagent.md / steps-teams.md を通る。RED/GREEN と REVIEW の修正役はいつも Claude の worker、Codex はレビュー（承認前の plan review と REVIEW）だけで、onboard の配る Codex コマンドも read-only。CONSTITUTION 原則 3・4 を改め ADR を追加。`tests/test-codex-mode-removed.sh` で「実行手順の codex exec はすべて read-only」などを固定し、変異 10/10 検出。REVIEW（Codex は利用上限で失敗、adversarial-reviewer が代行、直す 2）でテストの抜け道と原則 4 の読み違いを修正。Test Scripts 122) | refactor |
| 2026-11-11 | 20261111_1105: skill-script-base-paths (#292 を広げて修正。事業側の Cycle doc 112 件を読んだ計測で、導入先で `scripts/recall-candidates.sh` が見つからない実害 2 件と、引用符付きの plan_file で pre-red-gate が BLOCK した 1 件を確認。skill の手順にあるスクリプト呼び出し 25 か所（orchestrate 3 モード・COMMIT の pre-commit-gate・spec・red・learn・review）を `bash "<skill の Base directory>/../../scripts/..."` に揃え、`tests/test-skill-script-paths.sh` で全箇所の形・解決先・本体の外の repo での動作を固定。pre-red-gate は両端が同じ引用符のときだけ外し、信頼境界の検査は外した後の値にかける。変異 6/6 検出。REVIEW（Codex は利用上限で失敗、adversarial-reviewer が代行、直す 0）。Test Scripts 124。#295 起票) | fix |
| 2026-11-04 | 20261104_1025: pre-approve-gate (#291。承認前に Plan Review Record の hash と plan_presented を確かめる `scripts/gates/pre-approve-gate.sh` を追加し、spec Step 8 の末尾（ExitPlanMode の前）で流す。導入先には scripts/gates が無いので spec の Base directory からの相対で呼ぶ。hash の計算は `scripts/gates/plan-hash.sh` に集め、pre-red-gate と共有。hash 不一致の回復はレビューした版に戻すこと。変異 6/6 検出。REVIEW（Codex は使用量の上限で失敗、adversarial-reviewer が代行、直す 2）で hash 行が 2 本のときの判定の食い違いと CDPATH 環境での退行を修正。Test Scripts 123。#292 起票) | feat |

古い行（2026-10 以前）は [docs/archive/status-history.md](archive/status-history.md)。各版の内容は [CHANGELOG.md](../CHANGELOG.md)。

## In Progress

(none)。最新のリリースは v2.29.0（2026-12-16）。未処理の振り返り（cycle-retrospective が captured にしたもの）は 7 件で、処理は `/dev-crew:codify-insight`。

## TODO

今後の予定（R2 流れを軽くする → R1 エージェントの eval → R3 文面を削る → R4 導入先に決定論の道具 → R5 外側のループ）は [NEXT.md](NEXT.md) の「次の一手」。残っている課題は `gh issue list`。ROADMAP の v2.7 は 2026-12-09 に閉じた（[ROADMAP.md](../ROADMAP.md)）。

## Cycle Doc Lifecycle

| Status | Location | Meaning |
|--------|----------|---------|
| In Progress | `docs/cycles/` | 進行中の TDD サイクル |
| Done (unarchived) | `docs/cycles/` | 完了済み、未アーカイブ |
| Archived | `docs/cycles/archive/` | 完了・アーカイブ済み |
