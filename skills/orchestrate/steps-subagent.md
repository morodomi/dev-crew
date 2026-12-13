# TDD Orchestrate - Subagent Chain Mode

環境変数 `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS` が無効時の手順。
Cycle doc の作成・RED・GREEN・REFACTOR は PdM が直接行ってよい。委譲は任意で、委譲するフェーズは Task() で subagent に任せてコンテキストを分ける（目安: [reference.md](reference.md#delegation-decision-criteria)）。
REVIEW だけは常に実装と別の文脈（敵対的レビュー）で行う。

注: 委譲したフェーズは独立した subagent で実行される。重い作業は subagent 内で完結し、
PdM には結果サマリーのみ返却されるため、コンテキストが自然に圧縮される。

**Phase Summary は Block 境界のみ（2箇所）**: Agent Teams mode（5箇所）との非対称は意図的。
委譲したフェーズは既にコンテキスト分離されているため、
Block 内の中間 Phase Summary は冗長。Block 境界での永続化で十分。

## Block 0: Prerequisite Check

### 0. Codify notice (frontmatter-only scan)

```bash
n=0; for f in docs/cycles/*.md; do awk '/^---$/{c++;next} c==1{print}' "$f" 2>/dev/null | grep -E '^retro_status:[[:space:]]*captured[[:space:]]*$' >/dev/null && n=$((n+1)); done; echo "$n"
```

N が 1 以上なら「未処理の振り返りを持つ Cycle doc が N 件あります（retro_status: captured）。処理するときは /dev-crew:codify-insight を別に実行し、タスクとは別の commit にしてください。」と 1 行通知する。0 なら通知しない。件数にかかわらず次へ進む。
```bash
bash "<orchestrate の Base directory>/../../scripts/codify-landing.sh" . --count
```
N が 1 以上なら「rules に反映されていない codified の insight が N 件あります（上の bash から `--count` を外すと一覧）。反映は別の cycle で行ってください。」と 1 行通知する。未着地が 0 件なら通知しない。

planファイルを起点に開始地点を決定する:

### 1. planファイルの存在確認

planファイルに `## TDD Context` セクションがあるか確認する。

- **あり** → 1a. へ
- **なし** → 2. へ

### 1a. 未完了 Cycle doc の確認

frontmatter のみを対象に `phase: DONE` でないファイルを抽出（本文中の文字列に影響されない）:

```bash
for f in docs/cycles/*.md; do [ -f "$f" ] || continue; fm=$(awk '/^---$/{c++;next} c==1{print}' "$f"); echo "$fm" | grep -q '^phase:' || continue; echo "$fm" | grep -q 'phase: DONE' && continue; printf '%s\t%s\n' "$(echo "$fm" | awk 'sub(/^updated: */,""){gsub(/T/," ");print;exit}')" "$f"; done 2>/dev/null | sort | tail -1 | cut -f2
```

- **未完了 cycle doc あり** → Progress Log の最後の `- Phase completed` を持つエントリの次から再開する（Cycle doc を作った直後・GREEN の後など、どこで中断しても同じ規則）。ただし最後の `### ... - PRE-RED GATE` の記録が `- pre-red-gate: PASS` か `OVERRIDE（...）` でなければ（記録が無い、BLOCK のまま）、RED に進まず pre-red-gate から。委譲したかどうかは問わない
- **なし (DONE のみ or cycle doc なし)** → Block 1（Cycle doc 作成）へ直行

**典型的フロー**: spec → review --plan → approve → compact → orchestrate 自動起動時は、
plan ファイルが存在し cycle doc はまだないため Block 1 に直行する。

### 2. 新規開始 (plan mode)

plan ファイルが存在しない場合、plan mode で新規開始:

1. `Skill(dev-crew:spec)` でTDDコンテキスト設定（planファイルに記録）
2. 探索・設計・Test List・QAチェックをplan mode内で実施
3. `Skill(dev-crew:review, args: "--plan")` で設計レビュー
4. approve → auto-compact → normal modeへ → Block 1 へ

## Block 1: Cycle doc 作成

> Pre-Flight Check:
> - [ ] plan modeが承認済みか？
> - [ ] planファイルが存在するか？

### SYNC-PLAN（Cycle doc 作成）

PdM が `skills/spec/templates/cycle.md` に従って Cycle doc を直接作ってよい（frontmatter の retro_status: none・plan_file・codex_session_id、Scope、受け入れ条件、Test List、Progress Log の `### <時刻> - Plan Review (pre-approval)` に plan の Plan Review Record を写し `- Phase completed` で閉じる）。作った直後に Pre-RED Gate（下）を流して記録する。

委譲は任意。委譲するときは sync-plan（転記）→ architect（転記後検証、任意）の順で次の形を使う。委譲 prompt は `rules/agent-prompts.md` の契約に従う。

```
Task(subagent_type: "dev-crew:sync-plan", model: "sonnet", prompt: "planファイル: [path]。Cycle doc を生成し、plan の Plan Review Record（codex_session_id / reviewed_plan_hash 含む）を frontmatter/Progress Log へ転記せよ。")
→ sync-plan が Cycle doc 生成 + Plan Review Record 転記 → 結果 JSON 返却

Task(subagent_type: "dev-crew:architect", model: "sonnet", prompt: "plan ファイルと生成された Cycle doc [path] を比較し、Post-Transfer Verification を実施せよ。転記欠落=BLOCK / scope 実質変更=AskUserQuestion で再承認 / 観察のみ=DISCOVERED に記録。")
→ architect が転記後検証を実施 → 結果 JSON 返却（pre_review 付き）
```

architect を使ったときは、結果 JSON の `pre_review.verdict` で分岐する:

- PASS → Phase Summary 永続化 → Block 2a へ
- WARN → 警告ログ出力 → Phase Summary 永続化 → Block 2a へ（v5.0 互換）
- BLOCK → 転記をやり直す（max 1回）→ 再度 BLOCK ならユーザーに報告

転記の欠落は、architect を使わなくても Pre-RED Gate が BLOCK で知らせる。

### Delegation Decision

委譲するかは PdM が決める（delegation decision）。目安は [reference.md](reference.md#delegation-decision-criteria) の表で、lightweight threshold を下回る小さい変更は直接行い、大きい変更・並行で速くなる独立な作業・文脈を分けたい長い調査は委譲してよい。
委譲したフェーズの Task() が失敗したときは、PdM が直接行う（後述の Fallback）。
code の REVIEW は委譲の判断の対象外で、常に実装と別の文脈の敵対的レビューで行う。

### Phase Summary 永続化 (sync-plan→RED)

PdM が Cycle doc に Phase Summary を追記:

```markdown
### Phase: SYNC-PLAN - Completed at HH:MM
**Artifacts**: Cycle doc updated with PLAN section, Test List (N items)
**Decisions**: architecture=[approach], test strategy=[approach]
**Pre-Review**: verdict=[PASS/WARN/BLOCK], issues=[summary]
**Next Phase Input**: Test List items TC-01 ~ TC-NN
**Subagent**: agent_id={architect_agent_id}, tokens={total_tokens}（委譲していなければ「なし（PdM が直接）」）
- Phase completed
```

## Block 2: Implementation

**フェーズ入口契約**: 各フェーズ（RED/GREEN/REFACTOR/REVIEW/COMMIT）の開始時に Cycle doc を読み、現在 phase・Test List・Progress Log を把握してから作業する（compaction 直後でも cycle-scoped rules の再ロードを保証する入口 Read）。

> Pre-Flight Check:
> - [ ] Cycle doc があり、Pre-RED Gate を流して記録したか？
> - [ ] 直接行ったフェーズも Progress Log に `### <時刻> - <PHASE>` と `- Phase completed` を書き、frontmatter の phase と updated を更新したか？
> - [ ] REVIEW は実装と別の文脈で敵対的レビューを行うか？

### Pre-RED Gate (deterministic)

（導入先には scripts/ が無いので、skill の起動時に表示される Base directory からの相対で呼ぶ。Base directory が表示されない経路で文書を直接読んだ場合は、この文書がある skill のディレクトリと読む）

```bash
bash "<orchestrate の Base directory>/../../scripts/gates/pre-red-gate.sh" "$CYCLE_DOC"
```

exit 0 → 結果を Progress Log に entry で書いてから RED へ。exit 1 → BLOCK（gate の出力メッセージで不足ステップを案内。Plan Review (pre-approval) の転記の欠落・strict 契約違反等）。

結果は次の形で Progress Log に追記する（pre-commit-gate が最後の PRE-RED GATE entry を見る）。時刻は `date '+%Y-%m-%d %H:%M'` の実測値。

```
### YYYY-MM-DD HH:MM - PRE-RED GATE
- pre-red-gate: PASS
```

BLOCK のときは `- pre-red-gate: BLOCK（<gate の出力のうち BLOCK: で始まる行>）` で entry を書き、直して流し直したら新しい entry を足す。plan ファイルの上書きなどで直せず BLOCK が続くときは、AskUserQuestion で人間に確かめ、承認された場合だけ `- pre-red-gate: OVERRIDE（<承認内容>）` を書く。

> **MUST**: inline の awk/grep による弱チェックを直書きしない。強化された gate script が唯一の判定源（deterministic gate の単独完結原則、rules/multi-file-consistency.md 準拠）。

### RED

PdM がテストを直接書いてよい。委譲は任意。委譲するときは次の形を使い、委譲プロンプトは `rules/agent-prompts.md` の契約に従う。

```
Task(subagent_type: "dev-crew:red-worker", model: "sonnet", prompt: "Cycle doc: [path]. 担当テストケース: [TC-XX]. テストを作成し、失敗を確認せよ。")
→ red-worker が subagent 内でテスト作成
→ 結果 JSON 返却
```

どちらでも PdM がテスト失敗（RED 状態）を確認し、作ったテストの Test List の項目を TODO から WIP の見出しの下へ移し（`- [ ]` のまま）、`### <時刻> - RED` と `- Phase completed` を記録する。

`.claude/dev-crew.json` に `"fail_before_fix": true` がある repo では、直す前に落ちることを COMMIT の前に pre-commit-gate が確かめる（`scripts/gates/fail-before-fix.sh`。変えた `tests/test-*.sh` を直す前の版と今の版で流す）。直す前に落ちるテストを足さない cycle（文書だけ・リファクタ）は、Progress Log に `### <時刻> - FAIL-BEFORE-FIX` と `- fail-before-fix: 対象外（<理由>）` を書く。

### GREEN

PdM が実装を直接書いてよい。委譲は任意。委譲するときは次の形を使う。

```
Task(subagent_type: "dev-crew:green-worker", model: "sonnet", prompt: "Cycle doc: [path]. テストを通す最小限の実装を行え。")
→ green-worker が subagent 内で実装
→ 結果 JSON 返却
```

どちらでも PdM が全テスト成功（GREEN 状態）を確認し、通った Test List の項目を DONE の見出しの下へ移して `[x]` にし（見出しと節の並びは変えない。COMMIT の Test List Completion Gate が未完了の `- [ ] TC-` を BLOCK する）、`### <時刻> - GREEN` と `- Phase completed` を記録する。

### REFACTOR + Verification Gate

コード品質の改善（Skill(dev-crew:refactor) のチェックリスト）は任意。Verification Gate（テスト全PASS + 静的解析0件 + フォーマット）は必ず流し、結果を `### <時刻> - REFACTOR` に記録して `- Phase completed` で閉じる。REVIEW の修正の完了条件が、この記録の全テストの結果と比べる。

```
Skill(dev-crew:refactor)   # 改善するとき
→ チェックリスト駆動リファクタリング + Verification Gate（テスト全PASS + 静的解析0件 + フォーマット適用）
```

### VERIFY (Product Verification)

> NOTE: PdM が直接 Bash で実行する（advisory evidence のため、委譲不要）。

Cycle doc の `## Verification` セクションからコマンドを抽出して実行する。
Cycle doc `## Verification` セクション不在 or real-path invocation なし → WARN ログを出力しつつ advisory 非ブロッキングスキップ (rules/integration-verification.md)。
コマンド失敗は `|| true` で吸収（advisory: ブロッキングしない）。
結果を Evidence ディレクトリ (`/tmp/dev-crew-verify-{cycle-id}/`) に保存し、Progress Log に記録後、REVIEW へ進行する。
詳細: [reference.md](reference.md#product-verification)

### REVIEW

実装した文脈とは別の文脈で敵対的レビューを 1 回だけかけ、指摘を修正役が「直す / 人間に戻す / 記録のみ」に振り分ける。頼み方・振り分け・報告の型の単一出典は [adversarial-review.md](adversarial-review.md)。`review` skill は起動しない。

#### 手順

0. **対象の列挙**: `git diff HEAD --name-only` と `git ls-files --others --exclude-standard`（未追跡の新規ファイルを含める）。未追跡ファイルがあれば WARN を出し、レビュー対象に含める。ただし名前が `.env*`・`*.pem`・`*credentials*`・`*secret*` に当たる未追跡ファイルはレビュー対象から外し、WARN を出す（Codex は外部サービスなので秘密を送らない）。
1. **敵対的レビューを 1 回**: 入力は Cycle doc のパスと対象ファイルの一覧だけ。diff は渡さない（レビュー側が `git diff HEAD` を自分で実行して読み、未追跡ファイルは中身を読む）。レビュー結果は、どちらの経路でも固定のパス `/tmp/dev-crew-review-<cycle_id>/review.md` に置く（`<cycle_id>` は Cycle doc の frontmatter `cycle`。bash 呼び出しをまたいで使うので、変数に持たず固定のパスをそのまま書く）。`which codex` が成功するときは、前のセッションを resume しない。新しいセッションで Codex を実行する（`resume` しないのは、実装の文脈を持ち込まないため）:
   ```bash
   mkdir -p /tmp/dev-crew-review-<cycle_id>/scratch
   ```
   ```bash
   codex exec --sandbox read-only -o "/tmp/dev-crew-review-<cycle_id>/review.md" "<頼み方>" < /dev/null
   ```
   `<頼み方>` は adversarial-review.md の `## 頼み方` の依頼文に、Cycle doc のパスと対象ファイルの一覧を添えたもの。
   Codex が無い、または失敗した（error / timeout / 出力が空）ときは、新しい文脈の `dev-crew:adversarial-reviewer` に同じ入力と依頼文を渡す。前後で `worktree-fingerprint.sh` の出力を比べる:
   ```bash
   mkdir -p /tmp/dev-crew-review-<cycle_id>
   bash "<orchestrate の Base directory>/../../scripts/gates/worktree-fingerprint.sh" --list > /tmp/dev-crew-review-<cycle_id>/before.list
   before=$(bash "<orchestrate の Base directory>/../../scripts/gates/worktree-fingerprint.sh"); before_rc=$?
   ```
   ```
   Task(subagent_type: "dev-crew:adversarial-reviewer", model: "opus", prompt: "Cycle doc: [path]. 対象ファイル: [一覧]. adversarial-review.md の ## 頼み方 に従い、git diff HEAD を自分で実行して読み、実行して再現できた指摘だけを high にして報告せよ。作業ツリーを変えるな。")
   ```
   ```bash
   after=$(bash "<orchestrate の Base directory>/../../scripts/gates/worktree-fingerprint.sh"); after_rc=$?
   ```
   - PdM は adversarial-reviewer の返答を、Codex と同じパス `/tmp/dev-crew-review-<cycle_id>/review.md` のファイルに書き出す（返答を同じパスのファイルに書き出す。これで修正役への受け渡しが両経路で同じになる）
   - 前後それぞれの終了コードと出力の形（64 桁の 16 進）を確かめる。取得失敗・空・形違いなら BLOCK（一致とみなさない）
   - 前後が違えば作業ツリーが変わっている。レビューを無効にして BLOCK。BLOCK したら `--list` を取り直し、前後の --list の差を人間に見せる（何が変わったかを見るため）
   - adversarial-reviewer も失敗したら BLOCK し、人間に報告する（レビューを省略しない）
2. **修正**: 修正役を起動する前に、PdM が P1・P2 の指摘ごとに、レビュー結果にある場所（ファイル:行）で `bash "<orchestrate の Base directory>/../../scripts/gates/finding-in-diff.sh" <ファイル> <行>` を実行する（終了コード 0 = diff の中、1 = diff の外、2 = 判定できない）。終了コード 1 の指摘は、元からある欠陥として修正役に「直す」として渡さない。受け入れ条件に関わるなら「人間に戻す」、関わらないなら「記録のみ」にして DISCOVERED に回す。終了コード 0・2 と、場所が書かれていない指摘は、今までどおり修正役の振り分けに任せる。修正役の起動 prompt（Task の prompt）には、終了コード 1 の指摘を「直さない指摘: [ファイル:行 と、指摘の 1 行目]」として書く（番号ではなく場所と原文で指す）。「直さない指摘」は PdM が振り分け済みなので、修正役は振り分けも報告もしない。件数の行（直す / 人間に戻す / 記録のみ）は、PdM が照合で振り分けた分と、修正役の報告の分を足したものにする。修正役を起動しないときは、P3 の指摘を PdM が「記録のみ」として数える。「直す」が 0 件なら修正役を起動せず、記録（3）へ進む。照合の後に、P1・P2 のうち終了コード 1 でないものとして修正役へ渡す指摘が 1 件以上残れば、修正役を起動する。起動するときは、修正役には常にそのファイルを渡す（`/tmp/dev-crew-review-<cycle_id>/review.md`）。Codex 成功なら Codex の出力、代行なら PdM が書き出した返答で、どちらも同じパス。`Task(subagent_type: "dev-crew:green-worker", model: "sonnet", prompt: "Cycle doc: [path]. レビュー結果: /tmp/dev-crew-review-<cycle_id>/review.md. adversarial-review.md の ## 振り分け と ## 報告の型 に従え。直さない指摘: [ファイル:行 と、指摘の 1 行目]（無ければ「なし」）。")` に渡し、「直す」だけを直させ、直す前に呼び出し元の検索と今の動きの固定を済ませ、既存のテストを弱めさせない。
   - **未追跡ファイルの前後比較**: 修正役を起動する直前に、次のコマンドで未追跡ファイルの一覧を取って控える
     ```bash
     git ls-files --others --exclude-standard
     ```
   - 修正役が終わった後に、もう一度同じコマンドで一覧を取る
     ```bash
     git ls-files --others --exclude-standard
     ```
     増えたファイルのうち、修正役が報告で足したと書いたもの以外を、COMMIT 前の md の「片付け」に載せる（消すかどうかは人間が決める）
   - **修正段階の完了条件**: 修正役が success を返し、修正後に全件を流して、REFACTOR 完了時の全件結果（Progress Log の REFACTOR 記録）より新たに落ちていないこと。満たさなければ 1 回だけやり直し、それでも満たさなければ BLOCK して人間に報告する
   - 修正後に再レビューしない（レビューは回数でなく予算で止める。1 回かけたら終わり）
3. **記録**: PdM が Cycle doc の Progress Log に `### {date "+%Y-%m-%d %H:%M" の実測値} - REVIEW` の見出し、件数の行、`- Phase completed` を書き、frontmatter の phase / updated を更新する。件数の行は次のどれか:
   - `- Codex review: 直す N / 人間に戻す M / 記録のみ K`
   - `- Codex review: 失敗（<理由>）。adversarial-reviewer で代行: 直す N / 人間に戻す M / 記録のみ K`
   - `- Adversarial review: 直す N / 人間に戻す M / 記録のみ K`（Codex が無い環境）

   修正役が足したテストは、Cycle doc の Test List の DONE に `- [x] TC-R<n>: <テストファイル>::<テスト名>（REVIEW で追加）` の形で追記する（append-only）。
4. **COMMIT 前の判断点**: CLAUDE.md の判断点どおり、毎回 md を見せる。「人間に戻す」があれば、その md の先頭に「決めてほしいこと」として載せる。手順 2 で見つけた修正役の未追跡ファイルがあれば、「片付け」として載せる。
5. **セキュリティ**: security-reviewer は常時起動しない。敵対的レビューがセキュリティの問題を見つけたら、rules/security.md の「問題発見時」の手順がそのまま適用される。

### Phase Summary 永続化 (Block2→Block3)

Block 2 完了後、PdM が Cycle doc に Phase Summary を追記:

```markdown
### Phase: REVIEW - Completed at HH:MM
**Artifacts**: adversarial review results (/tmp/dev-crew-review-<cycle_id>/review.md: Codex output or the adversarial-reviewer reply written by PdM)
**Decisions**: 直す=N, 人間に戻す=M, 記録のみ=K
**Next Phase Input**: all tests passing, ready to commit
**Subagent**: agent_id={fixer_agent_id}, tokens={total_tokens}
```

### DISCOVERED 判断

REVIEW 完了後、Cycle doc の DISCOVERED セクションを確認し、
スコープ外の未起票項目を GitHub issue に起票する。
詳細は review の [reference.md](../review/reference.md#discovered-issue-起票) を参照。

### Block 2f: RETROSPECTIVE (cycle-retrospective)

DISCOVERED 完了後、COMMIT 前に実行する:

```
Skill(dev-crew:cycle-retrospective)
```

- 正常終了 (exit 0) → retro_status: captured または resolved → Block 3 へ
- abort signal (exit 1) → COMMIT をスキップして停止。「cycle-retrospective aborted by user. 手動で fix してから /orchestrate を再起動してください」と出力
- `default: abort`（安全側）。abort → BLOCK、proceed のみ Block 3 へ進行

## Block 3: Finalization

```
Skill(dev-crew:commit)
→ サイクル完了
```

### Auto-Learn (COMMIT 後)

条件を満たす場合、COMMIT 後に learn を自動実行:

1. `DEV_CREW_AUTO_LEARN=1` が設定されている
2. `${CLAUDE_PLUGIN_DATA}/observations/log.jsonl` が存在する
3. 前回 learn 以降の観測数が閾値 (20件) 以上

```
Skill(dev-crew:learn)
→ パターン抽出（失敗時: 警告ログのみ、COMMIT 完了をブロックしない）
```

## 判断基準

plan review（`review --plan`）の verdict は severity で判定する:

| Severity | 判定 | アクション |
|----------|------|-----------|
| いずれもなし | PASS | 次 Block へ自動進行 |
| important ≥ 1 (critical 0) | WARN | 警告ログ、次 Block へ自動進行 |
| critical ≥ 1 | BLOCK | 1回目: 自動再試行、2回目: ユーザーに報告 |

code mode の REVIEW は severity の集計で判定しない。REVIEW 節の流れに従い、BLOCK になるのは次の場合だけ: fingerprint の取得失敗・空・形違い、作業ツリーの変化、adversarial-reviewer の失敗、修正段階の完了条件を 2 回満たせなかったとき。「人間に戻す」は BLOCK ではなく COMMIT 前の md で人間に渡す。

## Fallback

委譲した Task() の起動に失敗した場合（subagent spawn エラー、タイムアウト等）に適用。

1. 警告を表示: 「Task() 委譲に失敗しました。PdM が直接行います。」
2. 該当フェーズを PdM が直接行う（直接行ってよいのは Cycle doc 作成・RED・GREEN・REFACTOR まで）:

| Phase | Fallback |
|-------|----------|
| SYNC-PLAN | PdM がテンプレートに従って Cycle doc を直接作る |
| RED | PdM が直接テストを書く（`Skill(dev-crew:red)` を使ってもよい） |
| GREEN | PdM が直接実装する（`Skill(dev-crew:green)` を使ってもよい） |
| REFACTOR | `Skill(dev-crew:refactor)` か、Verification Gate だけを流す |
| REVIEW | `Task(dev-crew:adversarial-reviewer)`。失敗したら BLOCK（PdM の自己レビューへの代行はしない。実装と別の文脈を保つ） |

3. Cycle doc の Progress Log に fallback を記録
4. Phase Summary の Subagent 行を `**Subagent**: fallback (PdM direct)` とする
