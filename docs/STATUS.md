# dev-crew Status

Last updated: 2026-12-09

## Completed (Recent)

| Date | Cycle | Type |
|------|-------|------|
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
| 2026-10-28 | 20261028_1047: review-fixer-location-check (#271。REVIEW の修正役を起動する前に、PdM が P1・P2 の指摘の場所を新しい `scripts/gates/finding-in-diff.sh` で diff と照らす。diff の外（元からある欠陥）の指摘は修正役に渡さず、受け入れ条件に関わるなら人間に戻す、関わらないなら記録のみ。判定できない・場所なしは今までどおり修正役に任せる。スクリプトは git の設定・環境変数・clean filter・バイナリ扱いで判定がずれる場合は 2。変異 19/19 検出。REVIEW（Codex、直す 3）で環境変数とバイナリ扱いを修正。Test Scripts 122) | feat |
| 2026-10-27 | 20261027_1750: sync-plan-completion-marker (#285。SYNC-PLAN の完了記録を書く 2 つの役が pre-red-gate の形を保証していなかった問題を修正。sync-plan エージェントは Step 4 で `### <ts> - SYNC-PLAN` + `- Phase completed` を書き、PdM の Phase Summary のテンプレートにも `- Phase completed` を足した。両経路の文面を doc から取り出して gate に通す契約テスト TC-R16 で固定（変異 12/12 検出）。codify-insight は別リポジトリへの deferred で issue URL を聞いて記録する。REVIEW（Codex、直す 1）で新しいテストの pipefail 下の `| grep -q` を here-string に。Test Scripts 121。#286 起票) | fix |
| 2026-10-20 | 20261020_0955: review-gaps (手順 1 の手直し。pre-commit-gate の照合を最後の REVIEW 節に限り、件数の行の形まで確かめる。REVIEW 節に完了記録が無くても後ろの節で通る穴、コードブロック内の見出しで節が切れる後退〔敵対的レビューで検出〕も修正 #265。commit のまとめを直す / 人間に戻す / 記録のみ に #266。元からある欠陥は直さない #272。後片付けと Test List 追記の担当、レビュー役の scratch ディレクトリ #273。#271 の機械的対策は次の cycle に分割。新しい REVIEW の流れで回した最初の cycle。Test Scripts 121) | fix |
| 2026-10-17 | 20261016_1645: adversarial-review-triage (フロー再設計 手順 1。code mode の REVIEW を、実装と別の文脈の敵対的レビュー 1 回（Codex は新しいセッション、無ければ新 agent adversarial-reviewer）+ 修正役による指摘の振り分け（直す / 人間に戻す / 記録のみ、直す前に呼び出し元の検索と今の動きの固定）に置き換え。多視点パネルは plan review と明示的な `review --code` に限定。Bash を持つレビュー役の前後で作業ツリーの実体を比べる worktree-fingerprint.sh を追加。CONSTITUTION 原則 2・5 を改訂し ADR を追加。REVIEW（Codex + 4 reviewer、WARN）で fingerprint の抜け道（git の clean filter などで変更を隠せる）を実測して修正。Test Scripts 120。#265-#270 起票) | feat |
| 2026-10-15 | 20261015_1750: codify-auto-run-stop (フロー再設計 手順 0。比較実験で現行フローが 9 回中 9 回タスク外の変更を commit に混ぜた原因 — orchestrate Block 0 の codify-insight 自動起動と、実行中の AI による rules 追記 — を止める。Block 0 は captured の Cycle doc 件数を 1 行通知するだけにし、codify-insight は `disable-model-invocation: true` で人間の `/dev-crew:codify-insight` のみ、編集範囲を Codify Decisions 追記と frontmatter 遷移に限定。REVIEW（Codex + 4 reviewer、WARN）で、旧スキャン由来の件数誤り（部分一致・pipefail 下の SIGPIPE）を fixture で再現して修正。Test Scripts 119 のまま。#259-#261 起票) | fix |
| 2026-10-05 | 20261005_1639: local-rules-separation (導入先フィードバック 2 件を修正。onboard が導入先独自の rules を mirror の上書きで消す問題 → `.claude/rules/local-<name>.md` に分離し onboard は触らない。codify-insight の反映先を plugin.json の name で本体/導入先に分岐。plan-discipline の baseline を Quick Commands 基準に一般化。REVIEW WARN 後、Socrates の反論を受けて plan の移行 3 段手順を削除（scope B、ユーザー選択）— 指摘の半分は手順自体が発生源だった。Codex 確認 1 回で TC-02 の順序 pin を追加し変異で検証。Test Scripts 118→119。#255-#257 起票) | fix |
| 2026-09-13 | 20260913_0059: runner-admission-snapshot (テスト実行の逐次化を機械化 — docs/NEXT.md item 4。run-tests.sh を正規 runner にし admission 3 条件 + immutable snapshot 実行（manifest 三者照合 A==B==C）+ 起動時掃除を実装。承認前 Codex plan review 5 ラウンドで設計を 3 回縮小（hook 単独 → runner+ロック → admission+snapshot）。ロックは Cycle C、hook は Cycle B へ分離。REVIEW は Codex/Claude competitive で BLOCK、**両者が互いに見落とした欠陥を検出**（Codex: manifest/copy の fail-open・引数契約の穴 / Claude: exit code 契約の破壊・子孫除外が dead code）。mini-iteration で変異検出 10/12 → **12/12**、TC 49 → 57。単一テスト経路は manifest batch 化で 31.5 秒 → 4.89 秒（--no-snapshot は不採用）。本 cycle 中に規律違反が 2 件追加（sync-plan / PdM）で計 6 件。Test Scripts 116→117。#234-#237 起票) | feat |
| 2026-09-10 | 20260910_1312: retro-insight-ledger (横断 retrospective 集計を script 化。6 repo の cycle doc から Retrospective 節の列挙項目を機械集計し 10 列 TSV 台帳へ — 以前報告した「130 retrospective / 失敗ペア 382 件」が再現不能だったことの修復。凍結文法 grammar v2（unit 7 形式・評価順・container 意味論・polarity 3 値）を実行前に確定。入力は immutable snapshot に固定し digest で同一性を検査、期待値は awk ではなく Python が独立導出。除外項目も SKIP 行として artifact に出す。実測 177 doc / 628 unit / unknown 456。REVIEW BLOCK(critical 7) → mini-iteration で TC 53→59、変異 11 件を検出可能に。実装 3 件修正後も生成物は byte 一致。Test Scripts 115→116。#225-#228 起票) | feat |
| 2026-09-08 | 20260908_1715: readme-agents-derived-numbers (#210 Cycle 2/2。AGENTS.md/README.md のツリー行と Skills 見出しから派生数値を削除し、pin していた逆向き契約 6 件を撤去 — TC-B1/B2、test-agents-md-count.sh ファイルごと、doc-consistency TC-01、cycle-retrospective TC-15、agents-md-propagation TC-14、review-integration TC-11。再混入防止の TC-33a〜f と helper assert_min_hits/assert_exact_hits を新設。negative 契約の regex は Codex plan review 4 ラウンドで作り直し、一般化を放棄して対象 2 行へ限定した round 4 で収束。REVIEW で TC-33d/e が vacuous だったことを 3 reviewer が独立に検出し行頭アンカー化。Test Scripts 116→115。#216-#221 起票) | refactor |
| 2026-09-07 | 20260907_1324: status-derived-numbers (#210 Cycle 1/2。STATUS.md の Current State 表〔派生数値 6 項目〕を削除 — Agents 値が 4.5 ヶ月誤ったまま誰も気づかなかった実測が根拠。それを pin していた 10 契約と pre-commit-gate の STATUS.md 同期 WARN、宙に浮いた doc 参照 9 file を一掃。onboard の指針を「数値は STATUS.md へ」から「派生数値は doc に書かない」へ反転。negative 契約 TC-29〜32f を新設し全対象に両側 oracle。REVIEW round1 BLOCK→硬化→round2 WARN。#214/#211 起票) | refactor |
| 2026-09-06 | 20260906_1120: staleness-hook-removal (orphan と判明した check-claude-md-staleness.sh を削除 #207。時間ベース警告は内容乖離の代理指標として機能していなかった。派生事実の契約テスト TC-20〜28 を新設 — AGENTS.md skills 集合 / CLAUDE.md Hooks 表 / skills 一覧 negative / STATUS 数値 / @AGENTS.md import。5 契約の検出力を oracle 実測。Agents 41→40 の実バグ修正。REVIEW WARN で helper の rc 分離など 9 件適用。#210-#212 起票) | refactor |
| 2026-09-04 | 20260904_1521: test-hooks-hermetic-fixtures (#144 壁時計依存 + #195 実ツリー fixture 汚染の根治。TC-05 系を fixture git repo + 相対 backdate へ、TC-03 を mktemp snapshot へ隔離。full suite 112→116/116 回復。REVIEW WARN で rc idiom 7 箇所・git 環境隔離・個別 assert 化を適用。Socrates が hook の orphan 状態と本体バグを検出 → #206-#208 起票) | fix |
| 2026-09-03 | 20260903_1130: severity-verdict (reviewer 数値スコア自己申告の全廃 #prompt-audit P1-1。severity 決定論集計 script severity-verdict.sh + JSON 検証 + INVALID 時 1 回 retry + fail-closed 差別化。REVIEW 自身で dogfood し BLOCK→硬化。Codex post-hoc review BLOCK→jq 型ガード + --invalid 引き継ぎ硬化。TC 33+13 件、Test Scripts 115→116。#201-#203 起票) | refactor |
| 2026-08-28 | 20260828_1030: agent-tools-scoping (agent frontmatter allowed-tools→tools 正規化 #194。33 agent を Read/Grep/Glob(+Bash 3) に限定、memory 保持 15 agent は disallowedTools: Write, Edit で読取専用化（PROBE D 実測 4 段）、TC-36〜46 契約、dast-crawler ツール名 drift 修正、CHANGELOG Breaking。#195〜#198 起票) | feat |
| 2026-07-24 | 20260724_1450: codified-rules-batch-19 (蓄積 codified insight 19 件を rule 条項化 — 8 cycle 分の未実装解消。TC-47〜65 契約 pin、override forgery 封鎖、Recall 初適用 cycle) | feat |
| 2026-07-23 | 20260723_1328: spec-forced-recall (強制想起本体 #187 R2。spec Step 7.2 + scripts/recall-candidates.sh — トレーラー優先・共変更・unique ペアハブ減衰・archive 二段解決。Test Scripts 114→115) | feat |
| 2026-07-23 | 20260723_1103: cycle-doc-trailer-and-recall-miss-question (強制想起 #187 先行実装。commit スキルに Cycle-Doc トレーラー自動付与 + cycle-retrospective に想起漏れ設問・固定 2 行スキーマ・二段回収契約。Test Scripts 113→114) | feat |
| 2026-07-21 | 20260721_1503: rules-load-trigger-reclassification (rules ロード契機 4 分類。7 workflow rules を cycle-scoped 化し常時ロード 449→103 行 77% 減。フェーズ入口 Read 契約 pin TC-05〜11、codify tier 仕様。#185/#186/#187 起票) | feat |
| 2026-07-17 | 20260717_1605: approval-reorder-cycle2 (narrative doc + onboard 配布テンプレートを新順序へ。onboard L521 security 修正、CHANGELOG [Unreleased]+Breaking、#179 close) | docs |
| 2026-07-17 | 20260717_1126: approval-reorder (Codex plan review を承認前へ移動。spec Step 8 + Plan Review Record 転記 + hash 同一性保証 + pre-red-gate 硬化。#176 実装、#179/#180/#181 起票) | feat |
| 2026-07-16 | 20260716_1328: doc-drift-fix (stale hook 記述3箇所 + 外部サポート文言 No external support 化 + ROADMAP 現在地 v2.12.0 + 再発ガード TC-07/08/19。#176/#177 起票) | docs |
| 2026-07-15 | 20260715_1346: v2.12-docs-alignment (CHANGELOG [2.12.0] + ROADMAP 現在地更新 + phase 図 COMMIT→DONE 終端、#157。v2.12.0 リリース準備) | docs |
| 2026-07-13 | 20260709_1313: reviewer-model-policy-v1 (review_policy で reviewer モデルを設定可能に。self=orchestrator 現モデル明示、HIGH escalation、NON-NEGOTIABLE floor 初契約化) | feat |
| 2026-07-09 | 20260709_1125: risk-classifier-doc-diff-fix (content signal を code hunk 限定化し doc-diff FP 解消、#164。SIGPIPE bug も修正) | fix |
| 2026-07-07 | 20260707_0936: codified-rules-batch-impl (codified rule 5 件実装 — plan-discipline/multi-file-consistency/test-patterns/agent-prompts + TC-42〜46) | feat |
| 2026-07-06 | 20260706_1216: codify-rules-impl-and-gate-drift-guard (codified rule 2 件実装 + section_grep fixed-string 化 + gate drift guard TC-24 + TC-16 rc ガード修正、#148) | feat |
| 2026-07-06 | 20260706_1020: phase-lifecycle-completion-gate (commit 時 DONE 遷移の orchestrate 整合 + 19 doc migration、#147) | fix |
| 2026-07-03 | 20260703_1650: parallel-skill-removal (parallel スキル削除 29→28、#142) | chore |
| 2026-07-03 | 20260703_1215: test-hardening-rule-codify (codify 済み insight 9 件実装 + inverse contract #143) | feat |
| 2026-07-02 | 20260702_1930: gate-active-cycle-fix (ACTIVE_CYCLE 選択修正 #145) | fix |
| 2026-07-02 | 20260702_1200: skill-inventory-cleanup (phase-compact/reload/strategy 3スキル削除 + quality description 先鋭化) | chore |
| 2026-05-25 | 20260525_1249: rule-and-review-synthesis-from-kimi-insight (並列 prompt 契約 + Step 5 Findings Synthesis) | docs |
| 2026-04-24 | 20260424_1119: DISCOVERED 3 項目 debt 解消 (careful allowed-tools + informal alias sweep 5 rule files × 2 mirror = 24 occurrences) | fix |
| 2026-04-22 | 20260421_2342: AGENTS.md agent count 41→40 整合 (pre-existing FAIL 解消, v2.7.0 dogfood 3回目) | fix |
| 2026-04-21 | eval-2: sync-plan.md Progress Log Format + cycle.md template INIT→KICKOFF 統一 + TC-14 kickoff word-boundary 修正 (v2.7.0 dogfood) | fix |
| 2026-04-21 | eval-1: test-doc-consistency.sh TC-02 CONSTITUTION 準拠修正 + meta test 新設 (v2.7.0 dogfood) | fix |
| 2026-04-21 | v2.7.0 リリース (Agile Loop Step 1: A1+A2a+A2b 統合 + post-commit fixes) | docs |
| 2026-04-20 | v2.7 Cycle A2b: orchestrate Block 2f 統合 + pre-commit-gate retro_status check enable + self-dogfood | feat |
| 2026-04-20 | v2.7 Cycle A2a: cycle-retrospective skill 本体 (advisory, SKILL.md + reference.md + state-ownership + docs sync) | feat |
| 2026-04-20 | v2.7 Cycle A1: retro_status foundation (validator + template + state-ownership + sync-plan) | feat |
| 2026-03-27 | v2.6.6: post-approve-gate廃止 + orchestrate TaskCreate導入 | refactor |
| 2026-03-27 | v2.6.5: Post-Approve sync-plan直接呼び出し禁止 + risk-classifier修正 | fix |
| 2026-03-26 | v2.6.4: hookのpwdをCLAUDE_PROJECT_DIRに置換 | fix |
| 2026-03-24 | v2.6.3: babysit-prバックログ削除 | chore |
| 2026-03-24 | #84: designer AI生成UIレビュー観点追加 (P-13〜P-17) | feat |
| 2026-03-24 | v2.6 Phase 31: Product Verification PoC | feat |
| 2026-03-24 | #102: pre-red/pre-commit gate 旧形式Cycle doc誤検出修正 | fix |
| 2026-03-24 | v2.6 Phase 30: ディレクトリ構造厳格化 | feat |
| 2026-03-23 | v2.6 Phase 29: CLAUDE_PLUGIN_DATA 移行 | refactor |
| 2026-03-23 | v2.6 Phase 28: On-demand hooks PoC (careful スキル) | feat |
| 2026-03-23 | v2.6 Phase 27: Gotchasセクション体系化 | feat |
| 2026-03-23 | #93: post-approve-gateフラグのプロジェクト分離 | fix |
| 2026-03-23 | #88: onboardテンプレートにno-verify-guard hook推奨追加 | feat |
| 2026-03-23 | v2.7 Phase 25: 動的スキルコンテンツ注入 段階的適用 | feat |
| 2026-03-23 | v2.7 Phase 24: 動的スキルコンテンツ注入 設計・PoC | feat |
| 2026-03-23 | v2.8 Phase 26: --no-verify hook（決定論的ブロック） | feat |
| 2026-03-18 | v2.5.0: Constitution-Driven Enforcement | feat |
| 2026-03-17 | v2.4.2: Phase 13 skill-map + Phase 18 Post-Approve Action 強制 | feat |
| 2026-03-17 | v2.4.1: DISCOVERED 修正 + ROADMAP 次期フェーズ追記 | fix |
| 2026-03-17 | v2.4 Phase 17: 統合・リリース (v2.4.0) | feat |
| 2026-03-17 | v2.4 Phase 16: Plan Review 強化 | feat |
| 2026-03-17 | v2.4 Phase 15.3: Socrates review pipeline 統合 | feat |
| 2026-03-17 | v2.4 Phase 15.1: test-reviewer 新設 | feat |
| 2026-03-16 | v2.4 Phase 14.4: performance-reviewer 強化 | feat |
| 2026-03-16 | v2.4 Phase 14.3: observability-reviewer 新設 | feat |
| 2026-03-16 | v2.4 Phase 14.2: api-contract-reviewer 新設 | feat |
| 2026-03-16 | v3 Phase 7: onboard CONSTITUTION 対応 (#75) | feat |
| 2026-03-16 | v3 Phase 6: CONSTITUTION authority migration (#75) | feat |
| 2026-03-15 | v2.1.0 決定論的ゲート強化 + Review品質改善 (#58-#66) | feat |
| 2026-03-15 | Onboard TDD Workflow + Codex Integration template hardening | feat |
| 2026-03-15 | Codex session isolation with Cycle ID-based binding (#55) | feat |
| 2026-03-15 | v2.0.1 Release (Codex integration fixes) | docs |
| 2026-03-15 | Codex delegation preference (#53) | feat |
| 2026-03-15 | Post-Approve Action ordering (#54) | fix |
| 2026-03-15 | v2.0.0 Release (Phase 11 完了) | docs |
| 2026-03-14 | Onboard reference hardening (Phase 6 DISCOVERED) | fix |
| 2026-03-14 | AGENTS.md skill propagation to onboard (Phase 6) | feat |
| 2026-03-14 | ADR template and decision records (Phase 5) | feat |
| 2026-03-14 | Codex delegation to orchestrate (Phase 4) | feat |
| 2026-03-14 | Codex debate protocol to kickoff (Phase 2) | feat |
| 2026-03-13 | sync-skills skill + AGENTS.md/CLAUDE.md separation | feat |
| 2026-03-12 | YAML frontmatter validation with yamllint | feat |
| 2026-03-09 | State ownership rules + frontmatter enrichment | feat |
| 2026-03-09 | RED skill complexity-based fast-path | feat |
| 2026-03-09 | Auto-kickoff after plan approve | feat |

## In Progress

(none)。手順 1 の手直しは 20261020_0955 で完了し、v2.20.1 でリリース済み。captured だった 4 cycle の insight は 2026-10-20 に codify-insight で判定済み（PR #281。rules への反映は 20261112_1138 で完了、#223）。SYNC-PLAN の完了記録の欠落（#285、20261027_1750）は v2.21.0 でリリース済み。#271（修正役を起動する前に、PdM が指摘の場所と diff を照らす）は 20261028_1047 で完了し、v2.22.0 でリリース済み。#291（承認前に Plan Review Record の hash と plan_presented を確かめる gate）は 20261104_1025 で完了し、v2.23.0 でリリース済み。2026-11-11 に事業側の Cycle doc 112 件で計測し、#292（skill のスクリプト呼び出しを Base directory からの相対に）を 20261111_1105 で完了、#297（codex_mode の full の経路を消す）を 20261111_1730 で完了（どちらも v2.24.0 でリリース済み）。#223（20261112_1138）と #295（20261118_2304、pre-commit-gate が pre-red-gate の記録を要求）と #277 の最小版（20261119_1323、plan-lint）は v2.25.0 でリリース済み。順番と理由は [NEXT.md](NEXT.md) の「現在地」を参照。

## TODO

- [x] v2.6 Phase 27: Gotchas セクション体系化
- [x] v2.6 Phase 28: On-demand hooks（フィージビリティスパイク）
- [x] v2.6 Phase 29: CLAUDE_PLUGIN_DATA 移行
- [x] v2.6 Phase 30: ディレクトリ構造厳格化
- [x] v2.6 Phase 31: Product Verification PoC
- [x] #84: designer AI生成UIレビュー観点追加
- [x] v2.6.3: babysit-prバックログ削除
- [x] v2.6.4: hookのpwd置換 + set -u除去
- [x] v2.6.5: Post-Approve sync-plan直接呼び出し禁止 + risk-classifier修正
- [x] v2.6.6: post-approve-gate廃止 + orchestrate TaskCreate導入
- [x] v2.7 Cycle A1: retro_status foundation (Step 1+1b 一括から Cycle 分割した結果の最小基盤) — 2026-04-20 完了
- [x] v2.7 Cycle A2: cycle-retrospective skill 本体 + orchestrate 統合 + pre-commit-gate enable + workflow/architecture/README/AGENTS/CLAUDE 同期 — A2b で完了 (2026-04-20)
- [x] v2.7 Step 1: cycle-retrospective skill (advisory, 抽出のみ inline) — A2a で完了 (2026-04-20)
- [x] **v2.7.0 リリース** — 2026-04-21 (Step 1 完成、PR #119/#120/#121/#122)
- [x] v2.7 Step 1b: codify-insight skill (手動起動の decide gate（2026-10 に自動起動を廃止）)
- [ ] v2.7 Step 1.5: captured 可視化 (一部完了: 未処理 Cycle doc 件数の通知。insight 件数ではない)
- [ ] v2.7 Step 2: search-task → agile-next 化 + Goal doc 新設
- [ ] v2.7 Step 3a: Cycle doc frontmatter 最小拡張
- [ ] (運用評価ポイント — Step 3b 以降の必要性を再判定)
- [ ] v2.7 Step 3b: flow metrics 構造化
- [ ] v2.7 Step 4: 知見 lifecycle (artifact metadata)
- [ ] v2.7 Step 5: knowledge-prune

詳細は [ROADMAP.md](../ROADMAP.md) 参照。設計根拠は [ADR-002](decisions/adr-cycle-retrospective.md)。

## Cycle Doc Lifecycle

| Status | Location | Meaning |
|--------|----------|---------|
| In Progress | `docs/cycles/` | 進行中の TDD サイクル |
| Done (unarchived) | `docs/cycles/` | 完了済み、未アーカイブ |
| Archived | `docs/cycles/archive/` | 完了・アーカイブ済み |
