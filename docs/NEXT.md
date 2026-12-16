# Next Steps

最終更新: 2026-12-09

次に何をするかの単一の参照点。着手したら該当項目を `docs/cycles/` の cycle doc へ移し、ここからは削る。issue の一覧は `gh issue list` を正とし、この doc に issue 番号の表を持たない（持つと腐る）。

---

## 現在地（2026-12-09）

開発フローの見直しは 2 段目に入った。1 段目（2026-10〜12）は「手順（中）は緩め、前と後は固める」で手順 0〜2 の最小版を出し、2026-12-03〜09 に P1〜P5（測る、軽い流れ、codify の落とし先、事故の評価セット、捨てる）を一巡して v2.27.0 で出した。終わった段の記録は [docs/archive/next-history-2026.md](archive/next-history-2026.md)。

2026-12-09 に、最近のモデルの成長を前提に流れ全体を考え直し、方向を決めた（ユーザー決定）。根拠と照らし合わせは [docs/research/harness-rethink-2026-12.md](research/harness-rethink-2026-12.md)。

**方向: 文面と固定の工程を減らし、決定論の検査と最後の確認に寄せる。**
- 残す: 受け入れ条件と人間の承認、gate と full suite、「直す前に落ちるテスト」の確認、最後の敵対的レビュー 1 回、COMMIT 前の人間の確認。承認前の plan review はリスクで残す（P4 で設計の欠陥を見つけた）
- 外す候補: 固定の役割と委譲の義務（PdM は実装しない、sync-plan・architect・red/green-worker）、途中の転記とその検証、フェーズの順の儀式、条件と理由の無いルール、ブースター
- 外すときの安全: 小さく外してリリースし、代わりの指標（リリース後の手直し、導入先から来る不具合、decision-ledger）を見る。エージェントの振る舞いの eval（R1）は、外すものが大きくなる R3 の前に 2〜3 件で作る
- 「ソフトウェアファクトリー」という言葉は使わず、具体的な手法の名前で書く

### 次の一手（2026-12-09 に決定）

1 段を 1 PR・1 リリースにする。着手するときに issue を立てる。

1. **R2 流れを軽くする**: 軽い流れを新しいコードにも標準にし、skill に書く。委譲は任意にする（使ってよい、使わなくてもよい）。「直す前に落ちるテスト」を決定論で確かめる（P4 の eval-replay と同じ考え方を cycle の中で）。旧手順 3（中を緩める）はここに吸収する。2026-12-13 時点: R2a（委譲を任意にする。gate・orchestrate・入口の文書とテンプレートの 3 段、v2.28.0）と R2b（直す前に落ちるテストを pre-commit-gate が確かめる。dev-crew だけで有効、導入先は R4）が終わり、R2 は完了。次は R1
2. **R1 エージェントの eval を最小で作る**: 事故のセットの直す前の commit と issue の文を渡して直させ、直した後のテストが通るかと費用を比べる。2〜3 件から。R3 の前に要る。2026-12-16 時点: `scripts/eval-agent.sh` を作り、3 件 × 当時の dev-crew の文面あり/なしを 1 回ずつ流した（[docs/evals/agent-runs.md](evals/agent-runs.md)）。結果は両方の条件で同じ（1 件 直った、2 件 直らず）、費用は文面ありが 3 割多い。直らずの 2 件は対象の挙動は直していて、隠したテストが当時の書式・文言まで固定していたため。R3 で使うには、テストが不具合の 1 行で決まる挙動だけを固定するケースを選ぶ。R1 は完了、次は R3
3. **R3 文面を削る**: rules（740 行）と skills（10,045 行）を、条件と理由の無いもの・モデルの限界から足したもの・ブースターから削る。文面を固定しているテスト（126 本中 108 本）も減らし、動きを見るテストに寄せる
4. **R4 導入先に決定論の道具を渡す**: 導入先で繰り返す指摘を、その導入先の lint ルール・テストに落とす。onboard は手順を書き写さず plugin を参照させる（#247）
5. **R5 外側のループ**: QA ループ・routine。R2〜R4 の後

残る issue の当たり先: #217（plan review の指摘の振り分け）は R2、#247 は R4、#267（最後のレビューの振り分けの文面）と #277（入口）は残す方の仕組みの改善。


### 手順とは別に残っていること（2026-12-09）

- codified の insight の rules への反映待ちは 0 件（`scripts/codify-landing.sh . --count`）。未処理の振り返り（retro_status: captured）は 7 件（2026-12-16 時点。数え方は orchestrate の Block 0 の frontmatter の走査）。処理するときは `/dev-crew:codify-insight`
- decision-ledger は session の記録が 30 日ほどで消えるので、それより短い間隔で `bash scripts/decision-ledger.sh record` を手で流す
- QA ループ（定期的に検査の仕組みそのものを直す、人を介さない回）は別の作業として試行中。dev-crew に入れるか独立した plugin にするかは、2 つ目のプロジェクトで回した後に決める（R5）
- observe-skills のログは Agent の行の大半で subagent_type が切れて取れない。直すなら個人の hook（dev-crew の外）

---

## 1. ポートフォリオとしての性格【決定済み 2026-09-11】

**決定**: dev-crew は洗練された成果物ではなく、AI と格闘した記録と、そこから実現した安定運用・思想を示すもの。社長個人のエンジニアとしてのポートフォリオの一部として位置づける。**cycle doc は削らない。**

この repo は公開ポートフォリオ（営業・転職）として維持する方針。資産は cycle doc に残る「AI コーディングの苦悩」— 失敗と成功のペア、BLOCK の記録、再実行と再発の記述（Retrospective の失敗-成功ペアは `scripts/retro-insight-ledger.sh` で再集計できる。BLOCK・再実行・再発の件数は集計対象外）。長期間の継続がないと貯まらない種類の記録で、再現困難。

**問題は価値ではなく伝わり方。** tracked な行の 3 分の 1 強が cycle doc で、読者が最初に開いた doc が 800 行の process 記録なら、読まれるのは「深さ」ではなく「要約できていない」。

### 決定の内容

主張は「plugin を作った」ではなく「格闘の記録 + そこから実現した安定運用 + 思想」。
cycle doc が差別化要因そのものであり、削減対象ではない。

### やること（事業側で 2〜3 サイクル回した後）

README に入口を作る。**削るのではなく navigate させる。** 3〜5 本の case study を選び、各 200 語で:

```
誤った仮説 → どう検出した → root cause → 作った再発防止契約 → 後続 cycle で再発しなかった証拠
```

候補（いずれも上記 5 点が揃っている）:

- `docs/cycles/20260904_1521_test-hooks-hermetic-fixtures.md` — 壁時計依存と実ツリー汚染の根治
- `docs/cycles/20260903_1130_severity-verdict.md` — reviewer の数値自己申告を廃し決定論集計へ
- `docs/cycles/20260908_1715_readme-agents-derived-numbers.md` — 派生数値を doc から撤去し再混入契約へ
- `docs/cycles/20260910_1312_retro-insight-ledger.md` — 再現不能だった集計を機械化。変異注入で oracle の弱さを数値化

失敗記録は、文脈が付いた瞬間に弱点ではなく能力の証明になる。

---

## 2. 履歴側の固有名【保留 2026-09-11】

1 は決定したが、2 の方針（A〜D）は保留。次回以降に回す。

tip からは除去済み（PR #230）。**履歴には残る。**

| 対象 | 規模 |
|---|---|
| 持株会社名 | 24 commit |
| 事業・顧客プロジェクト名 | 各 2〜7 commit |
| 削除した規約 doc（ドメイン + 外部 API 名 + 技術構成、55 行） | 履歴に全文 |
| 個人 Gmail | 382 commit（author email） |
| issue / PR の編集履歴 | 20 版前後。**UI 手作業でのみ削除可、API に mutation なし** |

### 選択肢

- **A. tip のみで受容** — 履歴と編集履歴は残る
- **B. in-place 書き換え（filter-repo + 強制 push）** — GitHub は rewrite 後も旧 commit が PR ref / cached SHA から到達可能と明記。PR diff も広く壊れる。**issue の編集履歴は git では消せない**
- **C. 旧 repo を rename + private 化し、sanitize 済み履歴で新 `dev-crew` を公開** — 汚染された issue / PR ごと private 側へ隔離できる。fork 0 / watcher 0 / star 1 なので移行コストは実質ゼロ
- **D. 受容 + 予防契約のみ** — remediation ではない。A〜C のいずれにも必須の追加策

**現時点の見立て: C が最も強い公開境界。** 1 の決定（cycle doc を資産として全保存）により「履歴は全量を持っていく」が前提になったため、C を採る場合も sanitize 対象は固有名のみで、commit 履歴そのものは維持される。残る論点は「issue / PR を移すか」。

`filter-repo --replace-text` は commit の親子関係・日時・message・diff をすべて維持する（変わるのは SHA）。「sanitize = 失う」ではない。

### 注意

- 個人 Gmail は「消すべき」ではなく「意図して選ぶ」項目。転職・営業用途なら本人と紐づくこと自体が目的でもある
- 強制 push は `.claude/rules/git-safety.md` で禁止。C を採れば不要

---

## 3・4（完了）

予防契約（2026-10-04、ADR-005）と逐次実行の機械化（2026-09-16、ADR-004）は完了した。記録は [docs/archive/next-history-2026.md](archive/next-history-2026.md)。

---

## issue

残っている課題は `gh issue list` を参照。
