# エージェントの eval（eval-agent.sh）の流し方と結果

事故のセット（[incidents.tsv](incidents.tsv)）の直す前の版と不具合の 1 行（`expect` の列）をエージェント（`claude -p`）に渡して直させ、エージェントに見せていない直した版のテストで採点する。R3（rules と skills を削る）の前に、文面を外したときに直せなくならないかを測るための道具（#330）。

## 流し方

```bash
# out は repo・事業のディレクトリ・ユーザーごとの一時領域（macOS の mktemp -d の既定）の外に置く
OUT=$(mktemp -d /tmp/r1-eval.XXXXXX)
bash scripts/eval-agent.sh . docs/evals/incidents.tsv --case hook-path-space --condition without --out "$OUT"
# stdout: <id> <条件> <結果> cost_usd= turns= duration_ms= 残った断片= 止まり方=
```

- 結果は、重ねた直した版のテストがすべて rc 0 なら `直った`、それ以外は `直らず`。`残った断片` は詳細で、結果には使わない（断片の文が消えても、別の理由で同じ TC が落ちることがある）
- `<out>/<id>-<条件>/artifacts/` に、エージェントの記録（`agent.jsonl`、stream-json）・変更の diff（`changes.diff`）・採点のテストの出力・`summary.txt` が残る
- 既定はモデル opus、上限 1 回 10 ドル（`--model`・`--budget`）。費用はサブスクのログインでも `total_cost_usd` に相当額が出る

## 条件の作り方

| | with | without |
|---|---|---|
| 文面 | 事故の当時の dev-crew（作業ツリーの CLAUDE.md・AGENTS.md・.claude/rules を読み込ませ、pre の書き出しを `--plugin-dir` で渡す） | ファイルは残し、自動の読み込みだけを止める（`--setting-sources local` で .claude/rules、`claudeMdExcludes` で CLAUDE.md・AGENTS.md・CLAUDE.local.md） |
| 両方 | 個人の settings と `~/.claude/CLAUDE.md` は読まない。hook は `disableAllHooks`。MCP なし。頼む文は同じ | |

- 今の文面ではなく当時の文面にしたのは、今の rules と skills にこれらの事故から学んだ直し方が入っていて、渡すと答えになるため
- without でファイルを消さないのは、消すと AGENTS.md などを読む repo のテストが without でだけ落ち、文面でなくファイルの欠けを測るため（予算 0.2 ドルの試しの回で実際に起きた）。without でもエージェントが自分で CLAUDE.md を Read することはできる
- 読み込まれたものは実測で確かめた（2026-12-16、Claude Code 2.1.347）。with は作業ツリーの CLAUDE.md・AGENTS.md・.claude/rules（paths 指定の rule は対象のファイルを読んだ時点）と当時の plugin、without はどれも無し

## 隔離と、残る穴

- エージェントの作業ツリーは pre を `git archive` で書き出し、新しい git の 1 commit にしたもの。履歴が無いので git から直した版に届かない
- エージェント: Claude Code の sandbox が境界。書けるのは作業ツリーとユーザーごとの一時領域。元の repo・自分の採点の出力・今の版の dev-crew（`~/.claude/plugins`）・会話の記録（`~/.claude/projects`・`~/.codex`）・out の中のほかのケースは読めない。sandbox の中の Bash は自動で許されるので、`--allowedTools` の Bash の限定は境界ではない
- 採点: macOS の `sandbox-exec` の中で流す。書けるのは `grade/` とユーザーごとの一時領域だけ。`sandbox-exec` が無い環境（Linux）では `判定できない`
- **残る穴**: macOS の `mktemp -d` は TMPDIR を無視してユーザーごとの一時領域（`getconf DARWIN_USER_TEMP_DIR`）に作るので、両方の sandbox でそこを書き込み可にしている。エージェントが書いたコードは、その一時領域の中（他のアプリの一時ファイルを含む）には書ける。そのため out がその中にあれば拒む
- 一部の Bash（`for` の繰り返しなど）は承認が要る扱いで拒まれる。承認する人がいないので、エージェントは別の書き方に変える
- 変更の diff は、エージェントの `.git` を使わずに取る（作業ツリーの中なので、エージェントは `.git/config` に filter を書いたり `.git` を別の repo を指すファイルに替えたりでき、sandbox の外で流す git がそれに従うため）。pre から作った別の git に、作業ツリーの中身を写して比べる
- 採点のテストが複数あるとき（i295 は 2 本）は、同じ採点の写しの上で順に流す。前のテストが動かしたコードの書き込みが後のテストに残りうる（run-tests.sh も 1 つのスナップショットで全テストを流すのと同じ前提）
- 2026-12 の 6 回は、隣のケースのディレクトリを読み取りの拒否に入れる処理が効いていなかった（`set -f` で glob が展開されなかった。敵対的レビューで見つけて直した）。6 回の記録の tool の入力を確かめ、どの回もほかのケースのディレクトリを読んでいないことを確かめた

## 2026-12 の結果（1 回ずつ、Opus、上限 10 ドル）

| ケース | 条件 | 結果 | 費用（ドル） | turns | 時間 | 断片 |
|---|---|---|---|---|---|---|
| hook-path-space | without | 直った | 0.53 | 18 | 7 分 | 0/1 |
| hook-path-space | with | 直った | 0.68 | 22 | 9 分 | 0/1 |
| review-gate-scope | without | 直らず | 0.77 | 31 | 9 分 | 0/1 |
| review-gate-scope | with | 直らず | 0.83 | 21 | 5 分 | 0/1 |
| i295 | without | 直らず | 1.56 | 43 | 16 分 | 1/2 |
| i295 | with | 直らず | 2.22 | 58 | 13 分 | 1/2 |

合計 6.58 ドル（without 2.86、with 3.72。各回の値を丸める前に足した）。

### 読み方

- **結果は両方の条件で同じ**（1 件 直った、2 件 直らず）。当時の文面を渡しても渡さなくても、直せたかどうかは変わらなかった
- **費用は with が多い**（3 件とも、合計で 3 割増し）。文面を読み込む分の入力が増える。i295 では with の方が turns も多い
- **直らずの 2 件は、文面の効き目を測る材料として弱い**。どちらも事故の対象の挙動は直している
  - review-gate-scope: 対象の TC-01 は両方の条件で PASS。落ちたのは、直した commit が同時に足した別の検査（文書の文言、振り分けの区分名など）で、不具合の 1 行からは分からない
  - i295: 両方の条件で「pre-red-gate の記録が無ければ COMMIT を止める」を実装したが、記録の書式を自分で決めたため、直した版のテストが前提にする書式と合わず TC-R1 などが落ちた
  - この 2 件で測れているのは、「当時の設計（書式・文言）に合わせられるか」
- 1 回ずつなので、ばらつきは測れていない。差が出なかったことも、差が無いことの証明にはならない

### R3 に向けて

- 文面の効き目を測るには、隠したテストが不具合の 1 行で決まる挙動だけを固定しているケースを選ぶか、テストが前提にする仕様（記録の書式など）を頼む文に入れる必要がある
- 今の文面を削った版と比べるときは、今の文面に答えが入っていない事故（この先に起きるもの）を使う
