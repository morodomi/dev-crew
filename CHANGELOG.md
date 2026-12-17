# Changelog

## [Unreleased]

### Changed

- **rules から、検査の無い一般的な注意を削った（R3a、#333）。** rules は 13 本・740 行から 9 本・375 行になった。`test-patterns.md`・`shell-scripts.md`・`plan-discipline.md`・`multi-file-consistency.md` を廃止し、`agent-prompts.md`・`doc-mutations.md`・`integration-verification.md`・`review-triage.md` から一般的な注意の条項を消した。Cycle doc の APPEND-ONLY・plan の承認後の不変・frontmatter の持ち主など dev-crew 固有の決まりと、常に読まれる git-safety・security・git-conventions は残した。R1 の eval では文面の有無で結果が変わらず費用だけが増え、文面の rule は自発的には適用されない（過去の cycle の記録）ため。消した条項が要るものだったと分かったら、文面でなく検査（gate・lint・テスト）として足す
- 消した条項の出典（codified の insight 125 件）は `docs/codify-withdrawn.md` に「R3 で削った」で記録した。取り下げの理由に「R3 で削った」を足し、codify-insight の Rule Tier Contract も合わせた
- spec の Step 5.5 は、導入先の `.claude/rules/local-plan-discipline.md` があれば読むだけになった
- 消した文面を固定していたテストを外した。`tests/test-codify-rule-docs.sh` は残る rule の契約だけを `tests/test-rule-docs.sh` に移し、`tests/test-rule-agent-prompts-parallel-clause.sh` と一緒に消した

### Added

- **導入先に残った廃止の rule を見つける `scripts/rules-retired.sh` を足し、onboard が削除を提案する。** `scripts/rules-retired.txt` に書いた廃止の名前のうち、導入先の `.claude/rules/` にあるものを、本体の過去のどれかの版（`docs/archive/rules-retired/<名前>.sha256` に git の履歴のすべての版の hash）と同じなら `same`、どの版とも違えば `modified`、途中か末端がリンクなら `link` と出す。導入先はそれぞれ違う版で onboard しているので、最後の版とだけ比べると、手を加えていない古い写しまで `modified` になる。「上流に無い」だけでは候補にしないので、導入先独自の rule と `local-*.md` は出ない。**導入先への影響**: 次の onboard で、廃止した 4 本の削除を提案される。手を加えたファイルは独自の行を `local-<名前>` に移すかを尋ねられ、断れば残る

### Fixed

- `tests/test-codify-landing.sh` の TC-12 が、Codify Decisions の `### 成功事例` の後の Decision で直前の Insight を上書きして読み、正しい台帳の行を誤って落としていたのを直した（`scripts/codify-landing.sh` は以前に同じ欠陥を直していた）

## [2.29.0] - 2026-12-16

### Added

- **エージェントに事故を直させて採点する eval を足した（R1、#330）。** `scripts/eval-agent.sh` は、事故のセット（`docs/evals/incidents.tsv`）の直す前の版と不具合の 1 行を `claude -p` に渡して直させ、エージェントに見せていない直した版のテストで採点する（直った / 直らず / 判定できない、費用・turns・時間）。条件は dev-crew の文面あり/なし。文面は事故の当時のもの（今の文面には、これらの事故から学んだ直し方が入っていて答えになる）。without はファイルを残し、自動の読み込み（CLAUDE.md・AGENTS.md・.claude/rules）だけを止める。エージェントの作業ツリーは履歴の無い書き出しで、Claude Code の sandbox が書き込みと読み取り（元の repo、今の版の dev-crew、会話の記録）を閉じる。採点のテストは macOS の `sandbox-exec` の中で流す。モデルを呼ぶ前に、採点の手順で直す前の版が落ち直した版が通ることを確かめる。結果は `docs/evals/agent-runs.md`

- **「直す前に落ちるテスト」を COMMIT の前に gate が確かめるようにした（#320 の R2b）。** 今までは RED の「失敗を確かめた」はモデルの申告だけだった。`scripts/gates/fail-before-fix.sh` は、main との merge-base から作業ツリーまでに変わった `tests/test-*.sh` を、使い捨てのコピーの上で今の版と直す前の版（基点の clone に変えたテストを重ねたもの）で流す。今の版で全部通り、直す前に 1 本以上が FAIL の行を出して落ちれば PASS。直す前の FAIL の行を出力に載せるので、何で落ちたかを COMMIT 前に人が見られる。`pre-commit-gate.sh` の 5 番目の検査として、`.claude/dev-crew.json` のトップレベルに `"fail_before_fix": true` がある repo でだけ流れる（dev-crew 自身で有効にした。導入先の動きは変わらない）。落ちるテストを足さない cycle（文書だけ・リファクタ）は、Progress Log に `- fail-before-fix: 対象外（<理由>）` を書けば通る。今の版で落ちるとき・判定できないとき（基点が無い、リンク、index と作業ツリーの食い違い、linked worktree）は通さない。commit skill を直接起動したときも、正本の gate を流す

### Changed

- **pre-commit-gate の PRE-RED GATE の記録の読み取りを、FAIL-BEFORE-FIX と共有する関数にし、穴を 4 つふさいだ。** 字下げ 3 文字までの fence、fence の長さ（4 つの backtick の中の 3 つの backtick の行で閉じない）、C ロケールで U+00A0 だけの理由、Progress Log の後ろの h1 や字下げした h2 の下の記録。どれも今までは PASS の記録として数えていた
- eval-replay.sh の clone の作り方・git の環境の外し方・リンクの検査・色の除去を `scripts/lib/replay-tree.sh` に移し、fail-before-fix.sh と共有した。eval-replay の振る舞いは変えていない
- eval-replay.sh の FAIL の行の照合（`frag_in_fail_lines`）も `scripts/lib/replay-tree.sh` に移し、eval-agent.sh と共有した。中身は変えていない

### Fixed

- **leak-guard が、リモートのブランチを消す push（`git push origin --delete <branch>`）を「検査できなかった」で止めていたのを直した。** 削除の push のブランチ名を送り出す元として読み、ローカルで既に消したブランチの commit を探して失敗していた。削除の push は内容を送らないので、`--delete`・`-d`（`-qd` などの束ねを含む）・`:<branch>` の refspec は検査せずに通す。ただし省くのは、ほかのオプションが送る ref を変えないもの（`-q`・`-v`・`-n`・`--porcelain`）だけのときに限る。後の `--no-delete`（省略形を含む）は削除を取り消して内容を送り、`--tags` などは送る ref を足すので、それ以外のオプションがあれば今までどおり検査する。削除と一緒に送る ref、`-o` の値としての `--delete`、`:` だけの refspec（matching の push）も今までどおり検査する

## [2.28.1] - 2026-12-12

### Fixed

- **commit skill の本文にある確認用の awk が、skill を読み込んだときに壊れていたのを直した。** Claude Code は skill の本文の `$0`・`$1`… と `$ARGUMENTS` を起動時の引数に置き換えるので、`$0 ~ /…/` が `Cycle ~ /…/` のようになり、モデルが読むコマンドが REVIEW 節も PRE-RED GATE 節も切り出せなくなっていた。awk の `$0` を、置き換えられず意味も同じ `$ 0` にした。決定論の gate（`scripts/gates/pre-commit-gate.sh`）は別ファイルで、影響を受けていない。`tests/test-skill-positional-args.sh` が、skills/ 以下の SKILL.md に置き換えられる記号が無いことと、commit skill の awk が正しい節を切り出すことを確かめる

## [2.28.0] - 2026-12-12

### Changed

- **入口の文書と導入先に配るテンプレートを「委譲は任意」にそろえた（#320 の R2a-2b）。** AGENTS.md・CLAUDE.md・README・docs/workflow.md・docs/architecture.md・docs/skill-map.md・spec の plan テンプレート・onboard のテンプレート・sync-plan と architect の定義・rules/doc-mutations から、「Edit/Write は直接行わず必ず委譲」「実装 → green-worker に委譲」と、sync-plan → architect を必須とする流れを外した。流れは `/orchestrate (Cycle doc → pre-red-gate → RED → …)` になり、PdM が Cycle doc・テスト・実装を直接書いてよく、sync-plan と architect は任意。転記の欠落は sync-plan の再実行でなく、Cycle doc を作った役が直す。docs/workflow.md と docs/skill-map.md の「pre-red-gate が sync-plan の完了を確かめる」は R2a-1 から事実と違っていたので、今の検査（承認前レビューの記録の必須項目と plan の hash）に合わせた。導入先では、onboard で新しく生成する CLAUDE.md の AI Behavior Principles から委譲の決まり（Delegation Rules）が無くなり、「委譲は任意」の節になる。既に生成済みの AGENTS.md は、onboard の更新チェックが旧い Workflow 行（orchestrate の括弧の中が sync-plan から始まる）を見つけて上書きを提案する（sync-plan を足す提案はやめた）

- **orchestrate で委譲を任意にし、PdM が Cycle doc・テスト・実装を直接書いてよいことにした（#320 の R2a-2a）。** sync-plan・architect・red-worker・green-worker は「委譲するとき」の分岐として残し、委譲するかは PdM が目安（変更 200 行以上か 3 ファイル以上、並行で速くなる作業、文脈を分けたい調査）で決める。REVIEW は今までどおり実装と別の文脈の敵対的レビューで行う。直接行ったフェーズも Progress Log に完了記録を書き、Test List を移す。REFACTOR はコードの改善だけ任意で、Verification Gate と結果の記録は必須。再開は Progress Log の最後の完了記録の次からで、architect の記録は求めない（最後の pre-red-gate が PASS でなければ gate から）。teams モードは、PdM が直接進めても REVIEW の前にチームを作る。orchestrate の allowed-tools に Edit を足した。steps-subagent と steps-teams の委譲の判断の食い違いを無くした

- **pre-red-gate が sync-plan の実行を求めないようにした（#320 の R2a-1）。** sync-plan は任意になった。承認前レビューの記録の strict 契約（Cycle doc の `Plan Review (pre-approval)` の転記と plan の hash の照合）は変えず、転記は sync-plan が書いても PdM が書いてもよい。外した検査は「sync-plan という語と Phase completed が同じエントリにある」だけを見ていて、「sync-plan は使わない」と書いたエントリでも通っていた
- **旧形式（plan_file も転記も無く `Plan Review` の見出しだけ）を通すのは、ファイル名の日付が 20260717 より前の Cycle doc だけにした。** それ以外は strict 契約を求めて BLOCK する。コードブロックの中の見出しは数えない。導入先で、strict 契約の入る前の dev-crew で 2026-07-17 以降に作った Cycle doc を進行中のまま更新した場合は RED の前で止まる。そのときは plan の Record を転記するか、人間の判断で pre-commit-gate の OVERRIDE を使う
- **plan_file 自体がシンボリックリンクなら、plan を読む前に BLOCK する。** 信頼する plan ディレクトリの中の名前で、外のファイルを読めないようにした
- **commit が RED / GREEN / REFACTOR / REVIEW の 4 つの完了記録を求めないようにした。** COMMIT の前に求めるのは、REVIEW の完了記録、Test List の完了、pre-commit-gate の検査。外した手順の `grep -q "- $phase"` は、grep がオプションと解釈して必ず失敗していた

## [2.27.0] - 2026-12-09

### Added

- **事故のセットと、検査を過去の commit に再生する `scripts/eval-replay.sh` を追加した。** `docs/evals/incidents.tsv` に、導入先から来た不具合 4 件とリリース後の手直し 4 件を置く（列は id・出どころ・直す前と直した後の commit・テスト・発火の断片・期待する指摘）。再生は commit ごとに履歴付きの clone を作り、直した commit のテストを直す前の版に当てて「発火 / 発火せず / 判定できない / 対象外」に分ける。直した後で落ちるもの、狙いと違う理由で落ちたものは発火に数えない。`--check '<cmd>'` は新しい検査を直す前・直した後・今の版で流し、終了コード 1 だけを発火とする（`--expect-out` で指摘の出力も求められる）。元の repo は変えず、スクリプト自身の git は利用者の環境変数と設定を外して流す。レビュー役・モデルの採点はまだ無い

### Changed

- **codify-insight の落とし先を ① 検査 → ② lint → ③ テスト → ④ 文書の順にした。** 2 回以上再発した insight を自動で `rule` に送るのをやめた。既存の条項があるのに再発したものには文面を足さず、この cycle で機械（テスト・レビュー）が止めていたら `no-codify`、検査・lint・テストで止められるなら `deferred`（Reason に段と見るものを書く）、どちらでもなければ既存の条項に統合する。導入先でも、codify で rules に足す件数が減り、deferred と no-codify が増える。理由は、rules に入れた教訓のうち既存の条項があるのに再発したものが続いたこと（2026-12-03 は 5 件中 3 件、2026-12-07 は 2 件）
- **2026-12-04 の 3 cycle の振り返りから、rules に 3 条を足した。** 実データを読む処理に REVIEW の直しを入れたら、実データで直す前の出力と diff を取ってから REVIEW を閉じる（integration-verification の既存の条項に統合）。使い捨てのスクリプトで数えた数を人に報告する前に、入力の形を生データで確かめる（plan-discipline）。テストの assert を外すときの変異は、外す TC の grep の文字列ごとに作る（test-patterns）

## [2.26.0] - 2026-12-07

### Changed

- **code mode の REVIEW の契約を test-adversarial-review.sh に一本化した (#270)。** test-codex-session-isolation と test-codex-delegation-interface から同じ契約を重ねて固定していた 5 つの TC を外し、外した TC だけが固定していた理由の文（`` `resume` しない ``）を TC-09e に移した。REVIEW の文言を変えるときに直すテストが減る

### Fixed

- **導入先に配る文書と全体図の古い記述を直した (#286、#282、#261、#257)。** red の Pre-RED Gate を古い awk から pre-red-gate.sh の呼び出しに替えた。全体図の REVIEW を敵対的レビュー 1 回 + 振り分けに描き直した。cycle-retrospective が captured にしたとき codify-insight を手で流す案内を出す。plan-discipline の snapshot の条項を Quick Commands に結び付け、onboard の rules の確認を導入先で流せる比較コマンドに替え、codify-insight の always tier に導入先での歯止めを書いた。test-patterns の終了コード取得パターンを、出力だけを見る形と終了コードも見る形に分けた

### Added

- **人間の判断点を数える `scripts/decision-ledger.sh` を追加した。** dev-crew の skill を使った session の記録（`~/.claude/projects/*/*.jsonl`）から AskUserQuestion の件数を数え、repo の外の台帳（既定は `~/.local/share/dev-crew/decision-ledger.tsv`、権限 600）に (session, 月) ごとに書く。数えるのは質問数、推奨どおり・別の選択肢・自由記述・複数選択・解析不能の数だけで、質問と答えの中身は書かない。`record` は何度流しても重複せず、記録が消えた session の行は残し、壊れた行のある session や件数が減った読み取りでは既存の行を上書きしない。`summary` は月ごとの質問数と推奨どおりの割合を出す。session の記録は 30 日ほどで消えるので、それより短い間隔で手で `record` を流す

## [2.25.0] - 2026-11-19

### Added

- **plan の受け入れ条件ごとに「確かめ方」を求める `scripts/gates/plan-lint.sh` を追加した。** plan の `## 受け入れ条件` に `- AC-N: <条件>` と、その下の `- 確かめ方:` を 1 行ずつ書く。確かめ方は テスト（Test List の TC-ID）・コマンド・人が確認・未定の 4 種類。節が無い、確かめ方が無い・不正、TC-ID が Test List に無い、「未定」の条件があると BLOCK し、未定の問いは 1 件 1 行で出す。spec の Step 7 の終わり（Codex の plan review の前）で流す。Plan File Template、Cycle doc のテンプレート、sync-plan の転記表に `## 受け入れ条件` を足した
- **codified の insight が rules に着地したかを数える `scripts/codify-landing.sh` を追加した (#223)。** rules の出典 `(<cycle_id> #N)` を逆リンクとして読み、rules に出典の無い codified・rule の insight を列挙する。導入先（`.claude/rules/` だけの repo）でも動く。orchestrate の Block 0 は未着地が 1 件以上あれば 1 行で知らせる（進行は止めない）。取り下げは `docs/codify-withdrawn.md` に理由付きで書く
- **gate・hook・skill の bash を書くときの rule `rules/shell-scripts.md` を追加した。** paths は `**/*.sh`・`scripts/**`・`skills/**`。今まで tests/** の rule にしか無く、実装側では読まれなかった教訓を置く

### Changed

- **pre-approve-gate が最後に plan-lint を呼ぶようにした。** 導入先では、次の版から承認前に受け入れ条件と確かめ方が求められる。確かめ方の決まらない条件は、承認の前に人へ問いとして返る。承認済みの cycle と実装中の cycle は影響を受けない（この gate は承認前にしか走らない）
- **pre-commit-gate が pre-red-gate の実行記録を要求するようにし、orchestrate の `SKILL.md` の Block 2a に gate の呼び出しを書いた (#295)。** Progress Log の最後の `### ... - PRE-RED GATE` entry に `- pre-red-gate: PASS`（または人間の承認を書いた `OVERRIDE（<承認内容>）`）が無ければ COMMIT 前に BLOCK する。導入先で進行中の cycle は、BLOCK の出力の `Run:` のコマンドを流し、結果の entry を Progress Log に足せば回復できる。plan ファイルの上書きなどで pre-red-gate が BLOCK して直せないときは、人間に確かめ、承認の後に OVERRIDE を書く
- **反映待ちだった codified の insight 66 件を rules に着地させた。** 同じ教訓は 1 条にまとめて出典を並べ、65 件を書き、消えた仕組みに依存する 1 件を取り下げた。rules は 657 行から 735 行になった。codify-insight の reference に、反映するときの出典の書き方を足した

## [2.24.0] - 2026-11-12

### Removed

- **codex_mode (full/no) と `skills/orchestrate/steps-codex.md` を削除した。** RED/GREEN を Codex に委譲する経路は、導入先 128 件の記録で full が 0 件だった。RED/GREEN と REVIEW の修正役は常に Claude の worker が担当する
- **Codex の用途をレビュー（承認前の plan review と code の REVIEW）だけにした。** どの `codex exec` も read-only で動く。onboard が導入先へ配る Codex コマンドも read-only にした

### Changed

- **CONSTITUTION §4 の原則 3・4 を改めた。** Codex は Reviewer だけ。Codex が無いとき、承認前の plan review は skip して `codex_unavailable` と記録し、code の REVIEW は adversarial-reviewer が代行する。経緯は `docs/decisions/adr-codex-review-only.md`

### Fixed

- **導入先で skill が呼ぶ本体スクリプトが見つからない問題を直した (#292)。** orchestrate・spec・red・learn・review の文書にあった `bash scripts/...` の相対呼び出しを、`bash "<skill の Base directory>/../../scripts/..."` の形にした。導入先の repo には `scripts/` が無いため、recall-candidates など本体のスクリプトが解決できなかった
- **frontmatter の `plan_file` が引用符付きだと pre-red-gate が BLOCK する問題を直した。** 両端が同じ引用符（`"…"` または `'…'`）のときだけ外してから検査する。片側だけの引用符は外さず、信頼境界の検査は外した後の値にかける

## [2.23.0] - 2026-11-05

### Added

- **承認前に Plan Review Record の hash と plan_presented を確かめる gate (`scripts/gates/pre-approve-gate.sh`) を追加。** 承認後の pre-red-gate で止まっても plan を直せないため、spec Step 8 の末尾（ExitPlanMode の前）で同じ hash 照合と `plan_presented` の記入を検査する。hash の計算は `scripts/gates/plan-hash.sh` の 1 か所にし、pre-approve-gate と pre-red-gate が共有する

## [2.22.0] - 2026-10-28

### Changed

- **REVIEW で、修正役を起動する前に PdM が指摘の場所を diff と照らすようにした。** `scripts/gates/finding-in-diff.sh <ファイル> <行>` が diff の中（0）・外（1）・判定不能（2）を返し、外の指摘は修正役に「直す」として渡さず「直さない指摘」として prompt に書く。元からある欠陥を直すために、修正役がほかの機能の動きを変えた計測例（`docs/research/review-fixer-impact-2026-10.md`）があったため

## [2.21.0] - 2026-10-27

### Fixed

- **SYNC-PLAN の完了記録を書く 2 つの役が、pre-red-gate の読む形を保証していなかった問題を修正。** sync-plan エージェントは Step 4 で SYNC-PLAN の完了エントリ（`### <ts> - SYNC-PLAN` + `- Phase completed`）を書いてから結果を返す。PdM の Phase Summary のテンプレート（steps-subagent / steps-teams）には `- Phase completed` を足した。KICKOFF と Plan Review の転記はどちらも単独では gate の条件を満たさず、散文の rule では再発したため、両経路を実際に pre-red-gate に通す契約テストで固定した
- **codify-insight が、別リポジトリへの deferred で issue URL を聞いて記録するようにした。** 直し先がこのリポジトリの外にある deferred では、AskUserQuestion（既存の 1 cycle 1 回の batch）で URL を聞き、Codify Decisions に `Upstream issue` として書く（起票しない場合は `未起票`）。codify-insight は Bash を持たず自分では起票できないため、起票されないまま途切れていた

## [2.20.1] - 2026-10-20

### Fixed

- **pre-commit gate が、別の節にある似た行で通っていた問題を修正。** 検査 1・2 は「最後の `### ... - REVIEW` 見出しから次の `### ` 見出しの手前まで」の節だけを見る。検査 2 は `- Codex review: 直す N / 人間に戻す M / 記録のみ K`（または Codex 失敗時の代行の形）まで確かめる。commit skill の Pre-COMMIT Gate も同じ式に揃えた
- **commit skill Step 5 のまとめを、REVIEW の区分に合わせた。** 旧区分 `Accept: X` をやめ、`直す N / 人間に戻す M / 記録のみ K` にした
- **REVIEW で、元からある欠陥まで直してしまう問題を修正。** 振り分けに「今回の diff が入れたものではない、元からある欠陥は直さない」項を足した。受け入れ条件に関わるなら「人間に戻す」、関わらないなら「記録のみ」にして DISCOVERED に回す
- **REVIEW の修正役が、キャッシュや足したテストを残す問題を修正。** 修正の前後で未追跡ファイルを比べ、修正役が報告していないものは COMMIT 前の md の「片付け」に載せる。足したテストは Test List に `TC-R<n>` で追記する。再現用の一時ファイルは、orchestrate が作る scratch ディレクトリに置く

## [2.20.0] - 2026-10-18

### Changed

- **コードレビュー（REVIEW）を、敵対的レビュー 1 回 + 指摘の振り分けにした。** Codex を既定のレビュー役にし、不在・失敗時は新しい agent `adversarial-reviewer`（Bash で不具合を再現。作業ツリーの不変は `scripts/gates/worktree-fingerprint.sh` の前後比較で確かめる）が代行する。reviewer パネル、code 側の Socrates Protocol、REVIEW の resume は既定の経路から外した（ファイルは plan review のために残す）。指摘は「直す / 人間に戻す / 記録のみ」に振り分け、既存の動きを変えるものだけを COMMIT 前に人間へ戻す。CONSTITUTION の原則 2「別の視点で壊しにいくレビュー」・原則 5「レビューは回数ではなく予算で止める」に改め、判断は `docs/decisions/adr-adversarial-review.md` に記録した

## [2.19.0] - 2026-10-16

### Changed

- **codify-insight を orchestrate から自動起動しないようにした。** Block 0 は未処理の振り返りを持つ Cycle doc の件数を通知するだけで、処理は人間が `/dev-crew:codify-insight` を別に実行する。自動起動がタスク外の変更を commit に混ぜ、rules まで書き換えたため。codify-insight は対象 Cycle doc 以外（rules 等）を編集しない契約にし、`disable-model-invocation: true` でモデルからの起動も塞いだ

### Fixed

- **onboard が導入先独自の rules を上書きして消す問題を修正。** `rules/*.md` を `.claude/rules/` へ identical mirror するため、導入先が mirror ファイルに足した条項は次の onboard で消えた。導入先独自の条項は `.claude/rules/local-<name>.md` に置き、onboard は `local-*.md` を触らない
  - 既存 mirror に導入先の行があれば、差分の承認時に `local-` へ移すよう案内する
  - codify-insight の反映先を、本体（`rules/` + mirror）と導入先（`.claude/rules/local-<name>.md`）に分けた。判定は `.claude-plugin/plugin.json` の `name`
  - spec と commit は、名前指定で読む rule の `local-` 対があれば併せて読む
- **`plan-discipline` の baseline 手順が dev-crew 本体専用だった問題を修正。** `bash run-tests.sh` は本体にしかないが、この rule は導入先すべてに mirror される。推奨を「AGENTS.md の Quick Commands（本体では Quick Start）のテストコマンドを実行する。正規 runner があればそれを使う」に一般化し、具体例は「dev-crew 本体の例」と明記した

## [2.18.2] - 2026-10-04

### Fixed

- **plugin のインストール先のパスに空白があると hook が動かなかった問題を修正。** `hooks/hooks.json` の 3 本と `skills/careful/SKILL.md` の hook が `${CLAUDE_PLUGIN_ROOT}` を引用符で囲んでおらず、パスが 2 語に割れて `No such file or directory`（rc=127）になっていた。`claude plugin validate` の warning 3 件もこれで消える（SKILL.md の hook は validate の検査対象外）

## [2.18.1] - 2026-10-04

### Added

- **公開 repo への固有名・実 path の混入を止める hook（ADR-005、#225）。** dev-crew repo の `.claude/settings.json` に PreToolUse（Bash）hook として登録し、Claude Code が `git commit` / `git push` / `gh pr|issue create|edit|comment` を実行する直前に、diff の追加行・commit message・PR / issue の本文を検査する。禁止語リストは repo の外（`~/.config/dev-crew/project-labels.tsv`）から読み、出力には禁止語を書かない。対象は dev-crew repo だけで、plugin の利用者には効かない

### Fixed

- **Codex への委譲が codex-cli 0.159 で動かなかった問題を修正。** 0.159 で `--full-auto` が廃止され、手順どおりに実行すると `unexpected argument` で止まっていた。加えて orchestrate の呼び出しはフラグを `resume` の後ろに置いており、`--full-auto` を外しても rc=2 になる形だった
  - RED / GREEN の委譲は `--sandbox workspace-write`、REVIEW と plan review は `--sandbox read-only`。フラグはすべて `resume` より前に置く
  - すべての `codex exec` 呼び出しに `< /dev/null` を付けた（stdin がパイプのままだとハングする）
  - onboard の配布テンプレートも同じ形にした。**導入済みの repo にある CLAUDE.md / AGENTS.md は自動では更新されない**ので、各 repo で該当行を直す（生成物の追従方法は #247）
- Progress Log の timestamp 条項（`rules/agent-prompts.md`）を、シェルでの追記を前提にした書き方から「`date` で実測した値を Edit で書く」へ改めた
- 参照資料 `false-positive-filter-reference.md` が `agents/` にあったため、説明なし・全ツール付きの agent として登録されていた。`skills/security-scan/` へ移動し、`agents/` には agent 以外を置かない契約テストを入れた
- 手順書と実装の食い違いを直した: commit skill の retro_status 不在時の説明（実際は BLOCK）、review-triage の tier 境界（0–29 / 30–59 / 60+）、行番号参照

### Removed

- review の Findings Synthesis から「Raw Findings を Cycle doc に append する」条項。2026-09 の cycle doc で 1 度も守られていなかった
- `ROADMAP.md` の「現在地」節。リリース時に更新する手順がなく v2.12.0 のまま止まっていた。リリース済みの内容はこの CHANGELOG を参照する（#177）

## [2.18.0] - 2026-09-17

> v2.17.0 からの**最終状態**を記す。途中の試行錯誤（`run-tests.sh` に積んだ機構を同じ期間内に削り直した経緯など）は各 cycle doc と `docs/decisions/adr-test-isolation-boundary.md` に残る。

### Added

- **`run-tests.sh` を dev-crew の正規 test runner にした。** フルスイートも単一テストも同じ入口を通る（`bash run-tests.sh` / `bash run-tests.sh tests/test-foo.sh`）。従来 `AGENTS.md` の inline ループと `run-tests.sh`（どこからも参照されない孤児）に二重化していた起動経路を一本化した
  - **起動前チェック**: 実行中のテストプロセス数のみ。0 でなければ開始しない
  - **immutable snapshot 上での実行**: リポジトリのコピーを作りその上で走らせる。実行中に live tree を書き換えても結果が汚れない。`TMPDIR` が repo 配下を指す場合は snapshot を source tree 内に作らないよう境界判定して退避する
  - **起動時の残骸警告**: 強制終了で残った snapshot を**削除せず警告のみ**。自動削除は停止・スリープ中の実行を巻き込み得るため採らない
  - **exit code**: `0`=全通過 / `1`=実行したテストの FAIL のみ / `2`=runner が開始不能（起動前チェック拒否・snapshot 作成失敗・コピー失敗）/ `3`=引数拒否。signal 終了（TERM=143 / INT=130 / HUP=129）は別枠
- `docs/OVERVIEW.md`（新規）: dev-crew の全体図。Mermaid で spec から COMMIT までの流れを示し、**人間が判断する場所と機械が止める場所**を色で分ける。ブラウザで読む前提
- `docs/decisions/adr-test-isolation-boundary.md`（ADR-004、accepted）: テスト実行をどこまで隔離するかの境界決定。**受容する失敗**を明記（混成 snapshot / 残骸は自動削除しない / 全スイートの保証は runner 実行時のみ / 自己・祖先除外は検証手段を失う / probe 利用不可時は fail-open）
- `scripts/retro-insight-ledger.sh`（新規）: 複数 repo の cycle doc の `## Retrospective` 節を凍結文法で機械集計し、行単位の TSV 台帳へ落とす。合計値ではなく `doc` + `line` 付きの台帳を成果物にすることで第三者が原典へ戻って検証できる
- `tests/test-run-tests-runner.sh` / `tests/test-retro-insight-ledger.sh`（新規）: いずれも全 TC が mktemp fixture で、実ツリーを読み書きしない
- `tests/test-doc-consistency.sh` に派生事実の契約テストを追加（#207）: `AGENTS.md` skills 名前集合 / `CLAUDE.md` Hooks 表 / skills 一覧 negative 契約 / `@AGENTS.md` import

### Changed

- **`CLAUDE.md` に人間の判断点を定義**: 計画の承認前 / 規模が予想を超えたとき / REVIEW 完了後・COMMIT 前 の 3 点。**terminal に長文を流して判断を求めない。実装の細部を裁定として投げない**
- `AGENTS.md` Quick Start と `rules/plan-discipline.md` の推奨・具体例を `bash run-tests.sh` へ。汎用テンプレート（`skills/onboard` / `skills/spec` / `skills/evolve`）は導入先に存在しないコマンドを配布しないため現行表記のまま注記のみ
- `rules/agent-prompts.md` の「読み取り並列・実行直列」条項に**完了通知の意味論**を追記: 完了通知は agent の turn が終わったことを示すだけで、起動した background descendant の終了を保証しない
- いずれも `.claude/rules/` 側の mirror を同時更新（`tests/test-rules-mirror.sh` が完全一致を要求）
- `skills/onboard/reference.md` の指針を「数値カウントは STATUS.md へ」から「**派生数値は doc に書かず実ファイルから導出する**」へ反転

### Removed

- **テストスイートの入れ子重複**: `tests/test-doc-consistency.sh` TC-13 と `tests/test-factory-model-adaptation.sh` TC-14 を削除。どちらも「全テストを実行する」だけで `run-tests.sh` と役割が重複し、前者が後者を除外していなかったため入れ子が二重になっていた。**延べ実行回数 458 → 117、フルスイート 13〜17 分 → 158 秒**
- `AGENTS.md` / `README.md` / `docs/STATUS.md` / `CLAUDE.md` の派生数値と、それらを pin していた逆向き契約（#207、#210）。doc に書かれた派生数値は読み手が実在せず drift を検出できない（`Agents` の値が約 4.5 ヶ月誤ったまま誰も気づかなかった実測が根拠）
- `scripts/hooks/check-claude-md-staleness.sh`（#207）: どこにも登録がない orphan であり、git commit 経過日数は「内容が現状と乖離しているか」の代理指標として機能していなかった

### Fixed

- **`run-tests.sh` が「テストを 1 件も実行せずに正常終了を報告する」欠陥**: 明示指定したテストが引数検証後・snapshot コピー前に消えると、実行ループが黙って読み飛ばし `PASS 0 / FAIL 0 / exit 0` になっていた。snapshot 側で再検証して拒否する
- `tests/test-hooks-structure.sh` の壁時計依存（#144）と実ツリー fixture 汚染（#195）

### Notes

- **速度改善の内訳**: 入れ子除去だけで 154.82 秒に到達し、`run-tests.sh` の縮小による追加短縮は約 4%（誤差域）。**縮小の価値は速度ではなく保守負債の削減にある**。入れ子は 2026-04 から認識されていたが対処は skip 条件の追加と timeout の 30→60→90 秒への延長で、約 5 ヶ月その構造を維持するコストを払い続けていた
- **起動前チェックから load と memory 判定を外した**: memory 判定は実態を測れていなかった（`free + inactive` で 6,198MB と報告する一方、実 `Pages free` は 75MB。この判定が通った直後にジョブが 2 回停止した）。load 判定は防いだ実績を測れなかった。**受容する失敗: CPU 混雑時にテストが遅くなる・他プロセスと競合する**
- **排他ロックは不採用**: 二重起動が潰すのは時間と負荷の無駄だけで、実害（実行中の tree 書き換えによる非再現 FAIL）は snapshot 実行で既に消えている。**残余リスク: 二重起動の TOCTOU**。必要性が実測されるまで採らない
- **`run-tests.sh` を経由しない inline ループは防げない**。`docs/NEXT.md` item 4 に残タスクとして記載

## [2.17.0] - 2026-09-04

### Breaking
- **13 reviewer agent + architect の JSON 出力契約から `blocking_score`（0-100 の自己申告スコア）が消える**。verdict への反映は `skills/review/severity-verdict.sh` による severity（critical/important/optional）の決定論的集計に一本化される。**消費側の対応**: `blocking_score` を直接 parse していた caller（自作スクリプト・外部連携）は、reviewer JSON の `.issues[].severity` を読み取り `skills/review/severity-verdict.sh verdict` に triage.json として渡す経路へ移行すること
- **verdict の取得方法が変わる**: verdict は `severity-verdict.sh verdict` の **stdout 1 行**（`BLOCK|WARN|PASS critical:N important:N optional:N invalid:M`）から取得する。**script の exit code 0 は PASS を意味しない** — `validate`/`verdict` とも「検証・集計そのものが正常に実行できた」ことのみを表す exit code であり、判定結果は必ず stdout 行を読んで確認すること（`INVALID-TRIAGE`/usage エラーのみ非 0 exit、正常系の BLOCK/WARN/PASS はいずれも exit 0）
- **jq 依存**: `severity-verdict.sh` は jq に依存する。jq が PATH 上に無い環境では `validate`/`verdict` とも `DEGRADED: jq not found` を返し、PdM が Severity 基準表を手動適用する prose 縮退経路に落ちる（fail-open。検証なしを BLOCK にはしない）

### Changed
- reviewer の 0-100 blocking_score 自己採点を廃止し、`skills/review/severity-verdict.sh` による severity 決定論集計（accept-apply/accept-defer の critical≥1→BLOCK / important≥1→WARN / else PASS、reject 除外）に置換
- reject 除外の明文化: 3-category triage で `reject` に分類された finding は severity に関わらず verdict 集計から除外される（severity=critical でも reject なら verdict に効かない）。旧 Score Aggregation でも「reject カテゴリは集計外」（final blocking_score は accept-apply/accept-defer のみから算出）であり意味論は保存 — 新方式ではこの除外が script の決定論集計として機械化された
- reviewer JSON 出力を `severity-verdict.sh validate` で jq 検証するようにした。INVALID の場合は該当 reviewer へ error 行を verbatim で含めて最大 1 回のみ re-request し、なお INVALID なら fail-closed で差別化する（security-reviewer/correctness-reviewer は BLOCK、その他は WARN floor。欠損を PASS に落とさない）

## [2.16.0] - 2026-08-29

### Breaking
- 33 agent（reviewer/attacker 系）が frontmatter `tools:` で権限を限定され、暗黙の「全ツール継承」を失う。旧 `allowed-tools` キーは subagent では無視されていたため、実効挙動の変化は「全権限 → 限定」である
- memory 保持 15 agent は `disallowedTools: Write, Edit` により Write/Edit ツール経由の memory 更新は不可（起動時注入の読取は可）。Bash を持つ recon-agent / dynamic-verifier はシェル経由の書込経路が残るため、完全な read-only ではない（残余リスクとして記録）

### Changed
- agent frontmatter の `allowed-tools`（skill 専用キーで subagent では無視されていた）を正規キー `tools` に正規化し、reviewer/attacker 系 33 agent の宣言ツールを Read/Grep/Glob（+必要な 3 件は Bash）に限定。memory 併用時は tools 宣言外の Write が memory 外にも使える（実測）ため、memory 保持 15 agent は `memory: project` を維持しつつ `disallowedTools: Write, Edit` を追加した。これにより Write/Edit ツール経由の memory 更新は不可（起動時注入の読取は可）。Bash を持つ recon-agent / dynamic-verifier はシェル経由の書込経路が残るため、完全な read-only ではない（残余リスクとして記録）

### Fixed
- dast-crawler の Playwright MCP ツール名 drift（`mcp__playwright__navigate` 等の旧名を `browser_` prefix 付き新名へ修正）

## [2.15.0] - 2026-07-27

### Added
- spec に強制想起（Forced Recall、Step 7.2）を追加（#187）: Files to Change 確定後・Step 8 の前に `scripts/recall-candidates.sh` を実行し、変更予定ファイルに関連する過去 cycle doc を決定論的に提示する。データソースは既存のもののみ（`git log --name-only` の共変更 + Cycle-Doc トレーラーの確定リンク優先）で、ハブファイルは IDF 相当で寄与を減衰。上位候補を助言者形式 3 点セット（何が起きたか / 当時の前提 / 今回も同じ前提か）で plan の `## Recall` に記録し、sync-plan が Cycle doc へ転記する。正本変更ゼロ・冪等・常駐プロセスなし
- コミットメッセージに `Cycle-Doc: <path>` トレーラーを付与（commit スキル）: feature コミットと cycle doc を機械可読なリンクで結ぶ。値は Cycle Doc Gate が解決した主サイクル 1 件の repo-relative パス。commit スキル以外の経路（release-skill・手動コミット）には付与しない
- cycle-retrospective に想起漏れ設問を追加: 「今回の手戻りは、過去のどの cycle doc を最初に読んでいれば防げたか」を全正常終了経路で `### 想起漏れ` 固定 2 行スキーマ（回答 `該当なし` or `docs/cycles/<file>.md`）に記録し、機械集計可能にする
- 20260709 以降の 8 cycle に蓄積された codified insight 19 件を rules へ条項化（rules/{test-patterns, plan-discipline, review-triage, agent-prompts, integration-verification, multi-file-consistency, doc-mutations}.md + .claude/rules/ の同名 mirror へ同時反映）: SIGPIPE consumer 禁止・図契約のノードトークン pin・多段 pipe rc 先取り + 権限拒否 fixture・negative sweep の新文言不一致 oracle・hash boundary fixture pin・doc 内 code block の見出し区間先行抽出・逆向き契約の相対アンカー禁止・機械可読契約の実行可能コマンド化・継承デフォルト前提の一次ソース確認・連番次値の実装実測・Block 0 codify の scope 同梱透明化・判定割れの機構分解 + 実測 oracle・tier テーブル置換の構造突合・委譲 worker のフェーズ完了マーカー必須・timestamp 契約の Progress Log 追記全般拡張・gate 強化の全 caller pin・順序反転の negative assert・current-state 更新の doc 全体 sweep。加えて skills/spec の Plan File Template に `override` フィールドと review_attempts 厳密形式注記を追記（両言語 lockstep）

## [2.14.0] - 2026-07-22

### Changed
- Rules をロード契機（always / cycle-scoped / file-scoped）で分類し、TDD workflow rules を Cycle doc 操作時に限定してロードする構成へ変更

## [2.13.0] - 2026-07-21

### Breaking
- 承認ゲートの意味論変更（approval-reorder、#176）: plan review の実行タイミングが人間承認の前（plan mode 内、spec Step 8）へ変更。新形式の（`plan_file` を持つ）cycle doc では pre-red-gate が `plan_file` と Plan Review Record の存在を要求するようになった（plan_file 不在の legacy cycle doc は従来通り弱い fallback で通過）

### Added
- approval-reorder（#176/#179）: spec に Step 8（承認前 plan review）を追加。Cycle 1（PR #182）で機構・実行時 memory・権威 doc（AGENTS/CLAUDE/workflow/README/architecture）を新順序へ更新。Cycle 2 で残る narrative doc（usability.md フロー図・ROADMAP.md 現在地）と onboard 生成テンプレート（AGENTS.md TDD Workflow / Post-Approve Action / Codex セッション作成の read-only 化）を新順序へ伝播

## [2.12.0] - 2026-07-15

reviewer モデルの設定機構 + 品質規律の codify + risk-classifier 精度改善。v2.11.0 リリース後に main へ蓄積した4サイクル（#148/#165、codified rule/#166、#164/#169、reviewer-policy v1/#173）を一括リリース。

### Breaking
- Code Mode の policy 対象 reviewer が、従来の `model: "sonnet"` 固定から `self`（orchestrator 自身の現在モデルを Task に明示指定）へ変更（#173）。既存 install（`.claude/dev-crew.json` に `review_policy` 未設定）でも既定 `self` が適用され、reviewer は sonnet ではなく実行中モデルで走る。品質・コストへの影響は実行モデルと環境の allowlist 次第。従来挙動に戻すには `review_policy.reviewer_model` を `"sonnet"` に、HIGH のみ上位にするには `escalate_high_to` を設定する。Plan Mode の固定 reviewer は対象外

### Added
- reviewer-policy v1（#173）: `.claude/dev-crew.json` の `review_policy` で Code Mode の reviewer モデルを設定可能に（`reviewer_model` / `escalate_high_to`、allowlist self/sonnet/haiku/opus/fable）。HIGH tier のみ上位モデルへ escalation。security+correctness の NON-NEGOTIABLE floor を初の契約テスト化（TC-04/06）。onboard が dev-crew.json + CLAUDE.md 宣言を生成
- codified rule 7件を rules に実装: (1) 否定形前提の全 grep 根拠 (2) multi-mode skill の全モード契約テスト pin (3) 隔離 snapshot の親構造複製 + N件同時 FAIL の cascade 切り分け (4) 裸 command-substitution の同型 sweep (5) 委譲 worker の timestamp date 実測（以上 #166）(6) frontmatter 区間限定編集 (7) section_grep heading の fixed-string 化（以上 #165）
- gate 選択ロジック drift guard（#148、test-phase-gate TC-24）

### Changed
- review-triage の LOW tier を correctness floor 厳格化（trivial でも security+correctness は常時必須）

### Fixed
- risk-classifier の doc-diff 過大スコア FP（#164/#169）: SQL/external/行数シグナルを code hunk 限定に。doc-centric cycle が誤って HIGH 判定される問題を修正。pipefail 下の pipe+grep -q SIGPIPE under-score bug も修正
- section_grep の ERE 解釈を fixed-string 化（#165、括弧付き見出しの silent no-match 解消）
- phase 図（workflow.md / architecture.md）に COMMIT→DONE 終端を反映（#157）

## [2.11.0] - 2026-07-06

スキル棚卸しと品質規律の自動契約化。skill-audit（外部レビュー）を起点に、
死蔵スキルの削除・ゲート機構の修復・「指示で防げない規約の契約テスト化」を一括で実施。

### Removed
- 死蔵スキル 4 種を削除（32→28）: phase-compact / reload / strategy / parallel（#142）。PreCompact hook は存続
- テストコメントの追跡ラベル（cycle 番号・issue 番号）を全除去し、自動 inverse contract（TC-17）で再混入を禁止（#151）

### Fixed
- pre-commit/pre-red gate の ACTIVE_CYCLE 選択を latest-updated + 明示指定に修正（#145）。first-non-DONE 選択により 2 ヶ月前の doc を検査していた穴を解消。skill 文書 7 ファイルの同型探索も統一
- commit 時の phase: DONE 遷移を orchestrate 全モード（SKILL.md / steps-subagent / steps-codex / steps-teams）で commit skill 委譲に統一（#147）。完了済み 19 doc を DONE へ migration し「non-DONE = active」の意味論を修復（TC-18 invariant）

### Added
- codified insight 14 件を rules 8 ファイル + red skill に実装: contiguous phrase pin / pre-existing count 実測 / baseline snapshot 隔離 / 読み取り並列・実行直列 / usage 実測 / 信頼ディレクトリ境界 / process-substitution rc 検査 / 2-strike rule / 委譲 prompt テンプレート監査 / Test List 遷移責務ほか
- red skill に Stage 3.5「False-pass 自己証明」を新設
- 削除スキル名の path-form inverse contract（TC-16、#143）
- quality 系スキル 6 種の description 先鋭化（トリガー語衝突の解消）

## [2.10.0] - 2026-07-01

### Added
- plan-discipline: count/status 変更 cycle の GREEN 検証を逆向き契約 sweep で全実行する規律（curated リスト禁止、#140）
- rules の path-scoping（#139）

## [2.9.0] - 2026-05-25

### Added
- agent-prompts: 並列起動時の prompt 契約（3+ subagent fan-out の担当範囲・出力形式・統合キー・検証条件）
- review: Step 5 Findings Synthesis

## [2.8.0] - 2026-04-27

### Added
- rules/ ⇄ .claude/rules/ の byte-identical mirror 体制（#132）
- integration-verification rule: Verification Gate に real-path invocation を必須化（#133）
- 蓄積 codify 決定 7 件の rule/skill 実装

### Fixed
- pre-existing 6 FAIL の全解消（full baseline 0 FAIL 達成）
- careful allowed-tools / informal alias sweep / risk-classifier FP ほか debt 解消

## [2.7.0] - 2026-04-21

Agile Loop Step 1: cycle-retrospective ループの実用完成。
TDD サイクル末尾で「最初の失敗 → 最終解 → 事前知識化」のペアを抽出し、
Cycle doc に永続化する。pre-commit-gate で deterministic に検証。

設計: [ADR-002](docs/decisions/adr-cycle-retrospective.md)
PRs: #119 (A1 foundation) / #120 (A2a skill 本体) / #121 (A2b orchestrate 統合) / #122 (post-commit fixes)

### Added

- `skills/cycle-retrospective/` 新規 skill
  - Hard Gate (Cycle doc 存在 + phase REVIEW/COMMIT/DONE)
  - Idempotency Check (retro_status != none → skip)
  - Extraction (mizchi 方式 failure → final fix → insight)
  - Output (## Retrospective を Cycle doc EOF に append、retro_status 遷移)
  - Override 2 路分離 (proceed / abort、default abort)
- `frontmatter.retro_status: none|captured|resolved` 必須フィールド
  - sync-plan agent が新規 cycle で `none` 初期化
  - cycle-retrospective が `none → captured` (insight あり) または `none → resolved` (no-lesson / extraction failed override) に遷移
- `orchestrate Block 2f`: REVIEW → DISCOVERED → cycle-retrospective → COMMIT の自動順序
- `pre-commit-gate.sh check 4`: retro_status の deterministic 検証
  - `captured` / `resolved` → PASS
  - `none` / 空値 / 不在 / 無効値 → BLOCK
- 新規テスト: `tests/test-frontmatter-retro-status.sh` / `test-cycle-retrospective.sh` / `test-pre-commit-gate-retro.sh` / `test-orchestrate-a2b.sh`

### Changed

- `validate-cycle-frontmatter.sh`: retro_status 値の strict validation + body contamination check (行頭限定)
- `rules/state-ownership.md`: cycle-retrospective 行追加 (retro_status / updated)
- `skills/orchestrate/SKILL.md`: 106 → 97 行に compress + Block 2f 挿入
- `skills/orchestrate/{reference, steps-subagent, steps-teams, steps-codex}.md`: Block 2f + abort handling
- `skills/commit/SKILL.md`: Pre-COMMIT Gate に retro_status check 追記
- `docs/workflow.md` / `docs/architecture.md` / `README.md` / `AGENTS.md` / `CLAUDE.md`: cycle-retrospective 同期
- `skills/spec/templates/cycle.md`: frontmatter に retro_status: none 追加 (placeholder セクションは入れない)

### Breaking (edge case only)

- `pre-commit-gate.sh` が `retro_status` 不在 cycle doc を BLOCK するようになった
  - A1 以降の新規 cycle は sync-plan が自動で `retro_status: none` を初期化、影響なし
  - Archived cycles は phase: DONE で gate skip、影響なし
  - 影響対象: A1 以前の in-progress cycle doc を upgrade 後に commit しようとする場合のみ
  - 対処: frontmatter に `retro_status: none` を手動追加して cycle-retrospective を実行

## [2.6.6] - 2026-03-27

post-approve-gate廃止とorchestrateプロセス強化。

### Changed

- post-approve-gateフラグを廃止し、orchestrate TaskCreateに移行
- orchestrate TaskCreateの7件全登録を必須化

## [2.6.5] - 2026-03-27

Post-Approve Action安全性強化とバグ修正。

### Fixed

- Post-Approve Actionでsync-planを直接呼ばせないルール追加
- risk-classifier.sh の grep -vc 0件時に整数比較エラー修正

## [2.6.4] - 2026-03-26

hook環境変数の修正。

### Fixed

- hookのpwdをCLAUDE_PROJECT_DIRに置換 + set -u除去

## [2.6.3] - 2026-03-24

バックログ整理。

### Removed

- babysit-prをBacklogから削除

## [2.0.2] - 2026-03-15

Codex セッション分離と onboard テンプレート品質強化。

### Added

- Codex session isolation: Cycle ID ベースのセッションバインディング (#55)
- onboard reference.md に TDD Workflow リテラルテンプレート追加（表記ブレ防止）
- onboard reference.md に Codex Integration リテラルテンプレート追加（Auto-orchestrate トリガー行含む）
- CLAUDE.md マージ戦略を最大3セクション（Codex Integration 追加）に更新

### Fixed

- onboard テンプレートの plan-review 記述を Codex 非依存に修正
- Migration セクションに Codex Integration を追加（整合性修正）

## [2.0.1] - 2026-03-15

Codex 統合の整理と委譲スコープの明確化。

### Changed

- P0: sync-plan から Codex Debate を削除。Codex Plan Review は Post-Approve Action に一本化
- P1: commit 後に Review Findings サマリーを表示（指摘内容・修正内容の可視化）
- P2: codex_mode (full/no) は RED/GREEN 委譲のみ制御。Plan Review と Code Review は Codex 利用可能なら常時 competitive に実行
- P2: steps-subagent.md / steps-teams.md の REVIEW に Codex competitive review を追加
- REFACTOR のワーディングを PHILOSOPHY.md に合わせて Claude 主担当に修正
- Post-Approve Action の Codex plan review を codex_mode から分離

### Fixed

- #53: Codex 委譲確認を plan-review 時に実施
- #54: Post-Approve Action の順序修正 (sync-plan → plan-review)

## [2.0.0] - 2026-03-15

Claude + Codex 統合開発フロー。60+ commits since v1.0.0.

### Phase 11: Claude + Codex 統合開発フロー

- 11.1: kickoff → sync-plan 移行（完全置換、エイリアスなし）
- 11.2: Codex 委譲インターフェース（orchestrate に Codex パス追加）
- 11.3: 競争的レビュー（Claude + Codex 並行レビュー、findings 集約）
- 11.5: マイグレーション検証（kickoff 参照 0 件確認）
- 11.6: onboard スキル改善（AGENTS.md/CLAUDE.md テンプレート、symlink/commit ガイダンス）
- 11.7: refactor スキル再構築（/simplify 依存解消、チェックリスト駆動）

### Phase 10: docs-reorganization

- PHILOSOPHY.md 作成（target philosophy 定義）
- ROADMAP.md 作成（Phase 11+ 計画）
- README.md 刷新（Claude + Codex Integration セクション）
- development-plan.md / skills-catalog.md アーカイブ化

### Phase 9: Codex 環境整備

- sync-skills スキル（Codex 用 symlink 生成）
- AGENTS.md / CLAUDE.md 分離
- YAML frontmatter validation (yamllint)

### Phase 8: State Ownership + RED Fast-path

- State ownership rules + frontmatter enrichment
- RED skill complexity-based fast-path
- Auto-kickoff after plan approve
- ADR template and decision records

## [1.0.0] - 2026-03-03

Initial public release. 33 agents, 29 skills, 3 rules, hook-based automation.

### Phase 7: Factory Model Adaptation

- Ambiguity Detection (Questioning Protocol) in init skill
- RED phase 3-stage split: Test Plan, Test Plan Review, Test Code
- 14 validation tests for factory model

### Phase 6: Next Evolution

- CLAUDE.md staleness detection hook
- Onboard template simplification
- Risk Classifier tuning (LOW threshold)
- On-Demand Capabilities research (OSS survey, E2E benchmark)

### Phase 5.5: Orchestrator Redesign

- Plan mode-driven workflow unification
- refactor skill with /simplify delegation
- Phase-compact + /compact natural context compression

### Phase 5: v2 Restructuring

- Unified review skill (quality-gate + plan-review merged)
- Risk Classifier: deterministic reviewer scaling (LOW/WARN/BLOCK)
- review-briefer (haiku) for input token compression
- design-reviewer: integrated design review (scope + architecture + risk)
- strategy skill for project planning phase

### Phase 4: Optimization

- Model selection hints in agent frontmatter
- Hook-based tool output filtering (git log, git diff)
- SKILL.md slim-down + Progressive Disclosure to reference.md

### Phase 3: Designer Agent

- designer.md with Japanese/Western UI/UX comparison
- Integrated into review skill (plan mode)

### Phase 2: phase-compact

- Phase-boundary context compaction skill
- Cycle doc persistence for cross-phase context
- Orchestrate skill integration

### Phase 1.5: Test Infrastructure

- test-plugin-structure.sh, test-agents-structure.sh, test-skills-structure.sh
- SKILL.md size enforcement (< 100 lines)

### Phase 1: Migration

- Consolidated tdd-core, tdd-*, redteam-core, meta-skills into single plugin
- Flat structure: agents/, skills/, rules/, hooks/
- Single plugin.json (marketplace.json removed)
