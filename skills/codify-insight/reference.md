# codify-insight Reference

## Annotation Format

`## Codify Decisions` セクションは Cycle doc の EOF に append する (APPEND-ONLY contract)。
既存 `## Retrospective` セクションは変更しない (Retrospective 不変)。

```markdown
## Codify Decisions

### Insight 1
- **Decision**: codified
- **Destination**: rule
- **Reason**: (optional for codified/no-codify, REQUIRED for deferred)
- **Decided**: YYYY-MM-DD HH:MM

### Insight 2
- **Decision**: deferred
- **Reason**: 別 cycle で実装予定 (required for deferred)
- **Upstream issue**: <issue URL> (別リポジトリへの deferred の場合だけ)
- **Decided**: YYYY-MM-DD HH:MM
```

## Fixed Decision Markers (contract-enforced, 変更禁止)

| Marker | Reason | Destination |
|--------|--------|-------------|
| `codified` | — | rule / skill / instinct / new-cycle / inline-update |
| `deferred` | REQUIRED | — |
| `no-codify` | optional | — |

3 canonical strings: `codified` / `deferred` / `no-codify`。言い換え禁止。

## Rule Tier Contract

destination `rule` は次の tier を必ず指定する。

| tier | paths | 用途 |
|------|-------|------|
| `always` | なし | 全セッションで必要なポリシー |
| `cycle-scoped` | 固定値 `docs/cycles/**` | TDD cycle 中に必要な規律 |
| `file-scoped` | repo-relative glob 必須 | 対象ファイル操作時だけ必要な規律 |

- `file-scoped` は `paths` に repo-relative glob の指定が必須。repo 全域に一致する glob（`**` 単独・`**/*` 等）は file-scoped として不正 — 実質 always であり、always の交換条件を回避できてしまうため always として申告する。
- `cycle-scoped` の `paths` は固定値 `docs/cycles/**` とし、個別指定は不要。
- `always` は `paths` なし。追加時は交換条件が必須で、既存 always rule の scoped 化・統合・削減を同時提示し、常時層凍結契約テストの上限内に収める。常時層凍結の契約テストは dev-crew 本体にだけある。導入先で `local-` に always を足すときは歯止めのテストが無いので、交換条件（既存の always の scoped 化・統合・削減）を人間に示して承認を取ってから足す。
- codify-insight は tier と paths を decision に記録するのみ。follow-up は別サイクルで行い、codify-insight の実行中には反映しない。反映先は follow-up 実装主体が、`.claude-plugin/plugin.json` の `name` が `dev-crew` か否かで分ける（`rules/` の有無では判定しない。導入先にも `rules/` ができ得るため）。本体は `rules/` 正本と `.claude/rules/` mirror に同時適用する。導入先（それ以外の全 repo）は `.claude/rules/local-<name>.md` に適用し、mirror には書かない（onboard reference の local- rules）。
- 反映するときは、条項の行か `## 出典` に `(<cycle_id> #N)` と書く（cycle_id は `YYYYMMDD_HHMM`）。統合した条項は複数の `<cycle_id> #N` を並べる。取り下げるときは `docs/codify-withdrawn.md` に `- <cycle_id> #N — <理由>` と書く。理由は 2 つだけ。「依存する仕組みが消えた」（消えた仕組みと、消えたことが分かる commit かパス）か、「R3 で削った」（流れの考え直しで検査の無い一般的な注意として rules から削った。削った rule のファイル名と cycle doc のパス）。`scripts/codify-landing.sh <repo_root>` が、この出典と台帳から未着地の insight を数える（`--count` は件数だけ）。

### 正例

`rule(tier=file-scoped, paths=tests/**)`

### 不正例

`rule` の tier 未指定は不正。`file-scoped` の paths 未指定も不正。

## Default Mode: Autonomous Batch Triage

default は autonomous。per-insight AskUserQuestion を標準動作にしない。
1 cycle 分の insights をまとめて判断し、`## Codify Decisions` を一括で追記する。

AskUserQuestion は fallback のみ:
- `skill` destination candidate
- `codified` vs `deferred` が low confidence
- user が interactive codify を明示要求

質問が必要でも 1 insight ごとではなく、1 cycle につき 1 回の batch 確認を優先する。

## Recurrence-aware Pre-triage (質問スキップ)

autonomous triage の前段で過去 cycle との recurrence を検査し、確信度の高い insight を自動処理して質問機会を減らす。

### Scan 範囲

直近 10 cycle docs (ファイル名 chronological 降順) の以下 2 section を対象:
- `## Retrospective` の `### Insight N:` heading title + 本文 key phrase
- `## Codify Decisions` の `### Insight N` の `Decision` / `Destination` / `Reason`

### 頻度閾値 (frequency_threshold)

default: **2 回**。同じ insight key phrase が過去 N cycles で threshold 以上 hit した場合、promotion 対象とする。

| Hit count | 自動判定 | 理由 |
|-----------|---------|------|
| 0 (novel) | autonomous triage へ | 初出、通常判断 |
| 1 | autonomous triage へ | 再発未確定、通常判断 |
| 2+ (既存の条項あり) | 落とし先の順の「既存の条項があるのに再発したもの」 | 文面を足しても防げなかった |
| 2+ (条項なし) | 落とし先の順で判定（`rule` は ④） | 再発確定 |
| 1+ で過去 `no-codify` 判定 | `no-codify` (duplicate negative) | 繰り返し no-codify と判定済 |

### Key phrase 抽出

- `### Insight N: <title>` の title 部分を取得
- title 冒頭 20 文字 + 主要 noun 2-3 語を signature とする
- signature で `grep -F` 相当の部分一致 scan (過剰 match を避けるため正規表現は避ける)

### Question 0 件の条件

以下すべて満たすと AskUserQuestion を実行しない:
- pre-triage ですべての insight が recurrence 判定済み
- 残りの autonomous triage が全て high-confidence (skill candidate なし、codified vs deferred 境界曖昧なし)
- user が interactive codify を要求していない
- 別リポジトリへの deferred が無い

この場合 `## Codify Decisions` を書き出して summary のみ print。

### Reason-aware duplicate-negative 例外 (cycle 20260424_1119 #4)

既存 frequency table の `1+ で過去 no-codify 判定` 行は、過去 reason が時限的
(「一般性未確認」「localized pattern」「運用習慣で十分」等) な場合、recurrence で
根拠が実証的に invalidate されうる。strict な duplicate-negative 適用は "永久に
codify できない" lock-in を生むため、pre-triage phase で past reason を LLM に読ませ
「この reason は recurrence で invalidate されるか？」を判定する。invalidate されれば
normal autonomous triage へ fallback、そうでなければ既存 duplicate-negative を維持。

**原文引用** (cycle 20260424_1119 Insight 4):
> recurrence-aware triage の "duplicate negative" rule には「過去 no-codify 理由が
> recurrence で無効化されたか」を判定する例外が必要。現行 rule は reason を unread で
> duplicate-negative 適用するが、recurrence 自体が reason を validate/invalidate する
> signal なので、reason-aware の判定に拡張する。

**generalize 理由**: cycle 20260424_1119 の Insight 2 処理 (過去 no-codify を recurrence
で上書きしてユーザー確認で codify 昇格) が cycle 特有の一度きりの運用判断ではなく、
「過去判断の根拠が時限的か恒常的か」という LLM triage の一般問題。rule 化で strict
duplicate-negative の機械適用を防ぎ、reason-aware 判定を標準化する。

**判定例** (reason が recurrence で invalidate されるケース):
- 「一般性未確認」 → 2 回目再発で一般性は実証済 → invalidate
- 「localized pattern」 → 他 context で再発 → invalidate
- 「運用習慣で十分」 → 運用違反が再発 → invalidate

## 別リポジトリへの deferred

対象は、Decision が `deferred` で、直し先がこのリポジトリの外にあるもの。典型例は、導入先で実行していて、直し先が dev-crew 本体の agents / skills / scripts / rules のとき。判定は Rule Tier Contract と同じく、`.claude-plugin/plugin.json` の `name` が `dev-crew` かどうかを使う。

issue の URL は AskUserQuestion で聞く。既存の 1 cycle につき 1 回の batch に含め、別の質問を増やさない。

- URL が答えられたら `- **Upstream issue**: <issue URL>` と書く
- 答えが無い、または起票しないと言われたら `- **Upstream issue**: 未起票` と書く

codify-insight は Bash を持たないので、自分では起票しない。URL を記録するだけ。編集範囲（Codify Decisions への追記）は変わらない。

## TDD Timing Heuristics

- pre-TDD / 次 cycle hardening（gate, checklist, prompt, test discipline）→ [落とし先の順](#落とし先の順)で ① 〜 ③ を先に当て、無理なら `codified` + `rule` or `inline-update`
- post-TDD の広い改善や follow-up が必要なもの → `deferred`（通常 `new-cycle`）
- observation-only / duplicate / 2nd-order note → `no-codify`
- `skill` は rare。2+ cycles 再発かつ複数 phase / repo で再利用できる workflow の時だけ選ぶ

## 落とし先の順

文書（rules）は再発を止めなかった。2026-12-03 の codify では rules に入れた 5 件のうち 3 件が既存の条項があるのに再発したもので、入れなかった 2 件は機械（テストと承認前のレビュー）が止めていた。落とし先は、機械で止められる段から当てる。

| 段 | 落とし先 | 止め方 |
|---|---|---|
| ① 検査 | gate・script | 決まった入力を見て BLOCK する |
| ② lint | lint・静的解析 | 書いた時点で警告・失敗にする |
| ③ テスト | 契約テスト・回帰テスト | full suite で落ちる |
| ④ 文書 | `rule`・`inline-update` | 読んだ人とモデルが従う |

- 上から当て、止められる最初の段を選ぶ
- ① 〜 ③ は codify-insight の実行中には作らない。`deferred` にし、Reason に「どの段で、何を見て止めるか」を書く。issue にするかは summary を見た人が決める（codify-insight は起票しない）
- ① 〜 ③ を作るのは、機械がまだ止めていない失敗だけにする。テスト・承認前のレビュー・敵対的レビューがすでに止めていたものは、作らずに `no-codify` とし、止めた仕組みを Reason に書く

**既存の条項があるのに再発したもの**: rules の出典 `(<cycle_id> #N)` か insight 本文が、同じ教訓の条項を名指ししているもの。文面を足さない。次の順に判定する。

1. 機械（テスト・レビュー）がこの cycle で止めていた → `no-codify`。Reason に止めた仕組みを書く
2. ① 〜 ③ のどれかで止められる → `deferred`。Reason に段と見るものを書く
3. どちらでもない → 既存の条項に統合する `codified`・`rule`。Reason に「統合」と、① 〜 ③ が無理な理由を書く

例: 20261204_1638 #1（逆向き契約の grep）は full suite が 1 回目で落とし、#2（実際の形で探す）は敵対的レビューが止めた。この規則ではどちらも 1 の `no-codify` になる。

## AskUserQuestion Options (verbatim, fallback only)

```
1. codify now
2. defer with reason
3. no-codify
```

`defer with reason` 選択時: reason 入力必須。未入力は再確認する。
`no-codify` 選択時: reason 入力は optional。

## APPEND-ONLY Contract

- 既存 `## Retrospective` セクションは **一切変更しない** (existing content unchanged)
- `## Codify Decisions` は Cycle doc の新しい EOF セクションとして append
- per-insight inline annotation は禁止 (APPEND-ONLY 違反)
- `### Insight N` heading が `## Codify Decisions` 内に存在する = 判定済み (idempotency)

## State Transition

`retro_status: captured` → `resolved` へ遷移するトリガ: **全 insight 判断完了時 (all insights judged)**。
partial 判定では captured を維持し、再実行で残 insight のみ処理する。

遷移時: `retro_status` と `updated` を frontmatter で更新。

## No Captured Cycles

captured cycles が見つからない場合 → no-op exit 0:

```
No captured cycles found. Nothing to codify.
```

ログ出力のみ、Cycle doc 変更なし。

## `codified` Marker MVP 意味論 (ADR-002 との scope 差)

`codified` は「この insight を codify すると判断した」ことの記録（AI 自動 triage / user 確認のどちらでも可）。
destination を明記して作業方向を固定する (judgment-only record)。

実際の書き出しは follow-up 作業。follow-up は別サイクルで行い、codify-insight の実行中には反映しない。
destination が rule 以外（skill / inline-update など）の場合も同じ。

ADR-002 L86「codify 実行は強制しない」との整合。

## Exit Contract

手動起動（人間が /dev-crew:codify-insight を呼ぶ）。orchestrate は起動しない。呼び出し元へ次を返す:

- 全 captured cycles が resolved → exit 0
- user mid-gate abort → exit 1 + stderr「codify-insight aborted by user.」。partial annotations は残し、frontmatter 遷移なし
- captured 残存（skill 異常終了）→ 次回の手動起動で再スキャン・再処理

## Failure Modes

| 状況 | 対応 |
|------|------|
| `retro_status: none` cycle | skip |
| `retro_status: resolved` cycle | skip (idempotent) |
| `## Retrospective` セクション空 | data integrity warning + skip |
| User mid-gate abort | partial annotations 残す、frontmatter 遷移なし |
| 複数 captured cycles | filename sort order (chronological) で順次処理 |
| rejected insight | instinct/learn/evolve に自動送りしない (ADR-002 L33) |
