# spec Reference

Detailed information for SKILL.md. Refer only when needed.

## Step 8: Pre-Approval Plan Review (Codex) {#step-8-pre-approval-plan-review}

Codex plan review は**承認前**（plan mode 内、ExitPlanMode 前）に実行する契約。Step 7 完了後に実行し、findings を draft plan へ直接反映してから最終版を1回だけ再レビューして打ち切る（cycle 20260717_1126_approval-reorder）。

### 手順

1. `codex exec --sandbox read-only "review plan <plan path>" < /dev/null` を実行する。session id は下記3段 fallback で取得する。sandbox は read-only に固定する（書き込みできる sandbox は plan mode の read-only 原則に反する）。`< /dev/null` を外すと stdin 待ちでハングする
2. findings を draft plan へ直接反映する
3. 最終版を1回だけ再レビューする: `codex exec --sandbox read-only resume <session-id> "..." < /dev/null`（**フラグは resume より前置**。後置は rc=2 実測済み。ここも `--sandbox read-only` 固定）
4. `## Plan Review Record` を plan に記録する（フィールド様式は下記）
5. 未解消 BLOCK は Record の `unresolved_blocks` に列挙し、承認提示文で人間の明示 override を要求する。人間が override した場合は verdict を `BLOCK-overridden` とし、Record の `override` フィールドに承認内容を引用する
6. Codex 不在時（`which codex` 失敗）: Step 8 の Codex 呼び出しは skip するが、**Record 自体の記録は必須**（詳細は下記「Codex 不在時」参照）
7. `plan_presented` を記入した後、ExitPlanMode の前に `bash "<spec の Base directory>/../../scripts/gates/pre-approve-gate.sh" <plan path>` を実行する（導入先には scripts/gates が無いので、spec skill の起動時に表示される Base directory からの相対で呼ぶ）。BLOCK なら直してから承認に進む。hash 不一致は最終レビューの後に plan が変わったことを意味する。再レビューは 1 回までなので、回復はレビューした版に戻すこと。どうしても残す変更は、承認提示文に「レビュー後の変更」として差分を示し、人間が承認した場合だけ `plan-hash.sh` の出力で記録し直し、その旨を Record の findings 要約に書く。黙って hash だけを記録し直さない

### codex_session_id 取得契約（3段 fallback）

1. stdout header の `session id:` 行から uuid を regex 抽出
2. (1) 失敗時: `~/.codex/sessions/<Y/M/D>/rollout-*-<uuid>.jsonl` の最新ファイル名から抽出（実行時刻突合で他セッション混入を排除）
3. (1)(2) 両方失敗時: `codex_session_id: ""` + `extraction_failed: true` を Record に記録し、degraded 経路（Step 8 の再レビューは `resume --last`）へフォールバックする

### Plan Review Record 様式（canonical フィールド）

| フィールド | 内容 |
|-----------|------|
| codex_session_id | uuid or ""（extraction_failed 時） |
| verdict | PASS / WARN / BLOCK-overridden |
| reviewed_plan_hash | 下記アルゴリズムで算出した sha256 |
| findings 要約 | attempt 毎の要約 |
| review_attempts | [{started, completed, verdict}, ...]（Codex 不在時は `[]`） |
| plan_presented | 承認提示時刻 |
| unresolved_blocks | なし or 列挙 |
| override | verdict が `BLOCK-overridden` の場合のみ必須。人間の明示承認を引用（例: 「〇〇の理由により承認、△△担当が確認」） |
| codex_unavailable | Codex 不在時のみ `true` を記録（存在しない場合はフィールド自体を省略） |

### 正準 hash アルゴリズム

plan ファイル中、**行全体が `## Plan Review Record` に一致する最初の行**より前の全内容（当該行を含まない、バイト列そのまま）の sha256:

```bash
awk '$0=="## Plan Review Record"{exit}{print}' plan.md | shasum -a 256
```

計算は `scripts/gates/plan-hash.sh` が唯一の実装で、pre-approve-gate と pre-red-gate が共有する。

承認前は pre-approve-gate.sh、承認後は pre-red-gate.sh（決定論的最終防衛、frontmatter `plan_file:` から再算出）が plan-hash.sh で照合する。sync-plan を使ったときは sync-plan も照合する。過去に部分文字列 split（`split("## Plan Review Record")`）による誤 hash が発生した実例あり — 必ず「行全体一致」で判定すること。

### Codex 不在時

`which codex` が失敗する場合、Codex 呼び出し（手順1-3）は skip するが、**`## Plan Review Record` 自体の記録は省略しない**（silent skip 禁止）。以下の形で Record を作成する:

- `verdict` / `reviewed_plan_hash`: Claude が自前で判定・算出する（`reviewed_plan_hash` は正準アルゴリズムで計算可能、Codex 不在でも算出できる）
- `review_attempts`: `[]`（空配列。Codex レビューを実施していないため）
- `codex_unavailable: true` を記録する

## Version comparison

Step 1 の version comparison では、`.claude/dev-crew.json` の `dev_crew_version` と `~/.claude/plugins/installed_plugins.json` の dev-crew バージョンを比較する。

```bash
RECORDED_VERSION=$(jq -r '.dev_crew_version // "unknown"' .claude/dev-crew.json 2>/dev/null)
PLUGIN_VERSION=$(jq -r '.plugins["dev-crew@dev-crew"][0].version // "unknown"' ~/.claude/plugins/installed_plugins.json 2>/dev/null)
```

判定手順:

1. `.claude/dev-crew.json` がなければ warning を表示して停止する。
2. `RECORDED_VERSION` または `PLUGIN_VERSION` が `unknown` なら warning を表示して停止する。
3. 両者が一致すれば続行する。
4. 不一致なら version mismatch warning を表示して停止する。

## Risk Score Assessment Details

### Score Thresholds (unified with review)

| Score | Result | Action |
|-------|--------|--------|
| 0-29 | PASS | Show confirmation, auto-proceed |
| 30-59 | WARN | Quick questions (Step 4.6), then Scope confirmation (Step 5) |
| 60-100 | BLOCK | Brainstorm & risk questions (Step 4.7) |

### Keyword Scores

| Category | Keywords | Score |
|----------|----------|-------|
| Security | login, auth, authorization, password, session, permission, token | +60 |
| External Dependency | API, external integration, payment, webhook, third-party | +60 |
| Data Impact | DB change, migration, schema, table creation | +60 |
| Scope Impact | refactoring, large-scale, system-wide, architecture | +40 |
| Limited | test addition, documentation, comment, README | +10 |
| UI Only | UI fix, color, text, typo, CSS, style | +10 |
| Default | None of the above | 0 |

### Assessment Logic

```
1. Partial match search user input against keywords
2. Same category: max 1 addition (no duplicates)
3. Different categories: sum up (max 100)
4. No match: default 0 (PASS)

Examples:
- "typo fix" = +10 → PASS
- "bug fix" = 0 → PASS (no keyword match)
- "refactoring" = +40 → WARN
- "auth feature" = +60 → BLOCK
- "auth + password" = +60 → BLOCK (same category)
- "auth + API" = +100 → BLOCK (different categories, capped)
```

### Multiple Risk Types

When multiple categories match, **execute all risk-type questions sequentially**.

```
Example: "Login feature with API integration and DB changes"
→ Security questions (auth method, 2FA, etc.)
→ External API questions (API auth, error handling, etc.)
→ Data change questions (existing data impact, rollback, etc.)
```

Record all answers in the Cycle doc.

### WARN Questions (30-59)

Ask 2 lightweight questions to confirm scope before proceeding. Results are NOT recorded in Cycle doc.

```yaml
questions:
  - question: "Have you considered alternative approaches?"
    header: "Alternatives"
    options:
      - label: "Yes, this is the best option"
        description: "Evaluated alternatives and chose this"
      - label: "No, but scope is small enough"
        description: "Low risk, proceed anyway"
      - label: "Want to discuss options"
        description: "Need more exploration"
    multiSelect: false
  - question: "Do you understand the impact scope?"
    header: "Impact"
    options:
      - label: "Yes, limited to specific files"
        description: "Clear boundaries, low risk"
      - label: "Yes, but touches multiple areas"
        description: "Broader scope, manageable"
      - label: "Not sure, need to investigate"
        description: "May need more analysis"
    multiSelect: false
```

**Purpose**: Quick sanity check for medium-risk changes without the full BLOCK interview.

### Brainstorm Questions (BLOCK: 60+)

Before diving into risk-type questions, clarify the core problem:

```yaml
questions:
  - question: "What problem are you really trying to solve?"
    header: "Problem"
    options:
      - label: "User request"
        description: "Users explicitly asked for this feature"
      - label: "Technical debt"
        description: "Existing code is causing issues"
      - label: "Business requirement"
        description: "Required for business goals"
      - label: "Performance issue"
        description: "Current system is too slow"
    multiSelect: false
  - question: "Have you considered alternative approaches?"
    header: "Alternatives"
    options:
      - label: "Yes, this is the best option"
        description: "Evaluated alternatives and chose this"
      - label: "No, need to explore more"
        description: "Want to discuss other options"
      - label: "Partial solution exists"
        description: "Can extend existing functionality"
    multiSelect: false
```

**Purpose**: Prevent over-engineering by ensuring the problem is well-understood before implementation.

Reference: [superpowers/brainstorming](https://github.com/obra/superpowers/blob/main/skills/brainstorming/SKILL.md)

### Risk-Type Questions (BLOCK: 60+)

Execute AskUserQuestion based on detected keywords:

#### Security (login, auth, permission, password)

```yaml
questions:
  - question: "Which authentication method will you use?"
    header: "Auth"
    options:
      - label: "Session"
        description: "Server-side session management"
      - label: "JWT"
        description: "Token-based authentication"
      - label: "OAuth"
        description: "External provider integration"
      - label: "Extend existing"
        description: "Extend current auth system"
    multiSelect: false
  - question: "Target users?"
    header: "Users"
    options:
      - label: "Regular users"
        description: "Standard end users"
      - label: "Admins"
        description: "Users with admin privileges"
      - label: "Both"
        description: "Separated by permission level"
    multiSelect: false
  - question: "Is 2FA (two-factor authentication) required?"
    header: "2FA"
    options:
      - label: "Required"
        description: "Implement from initial release"
      - label: "Not required"
        description: "Password only"
      - label: "Consider later"
        description: "Plan to add in future"
    multiSelect: false
```

#### External Integration (API, webhook, payment, third-party)

```yaml
questions:
  - question: "API authentication method?"
    header: "API Auth"
    options:
      - label: "API Key"
        description: "Static key authentication"
      - label: "OAuth2"
        description: "Token-based"
      - label: "Signed request"
        description: "HMAC signature, etc."
    multiSelect: false
  - question: "Error handling strategy?"
    header: "Errors"
    options:
      - label: "Retry"
        description: "Retry on failure"
      - label: "Fallback"
        description: "Switch to alternative"
      - label: "Immediate error"
        description: "Notify user"
    multiSelect: true  # Retry + fallback combination is common
  - question: "Rate limiting approach?"
    header: "Rate Limit"
    options:
      - label: "Queuing"
        description: "Manage requests in queue"
      - label: "Backoff"
        description: "Exponential backoff retry"
      - label: "Not needed"
        description: "Won't hit limits"
    multiSelect: false
```

#### Data Changes (DB, migration, schema)

```yaml
questions:
  - question: "Impact on existing data?"
    header: "Data Impact"
    options:
      - label: "No impact"
        description: "New tables/columns only"
      - label: "Data conversion needed"
        description: "Migrate existing data"
      - label: "Data deletion"
        description: "Delete/merge some data"
    multiSelect: false
  - question: "Rollback method?"
    header: "Rollback"
    options:
      - label: "Auto rollback"
        description: "Down migration supported"
      - label: "Manual recovery"
        description: "Restore from backup"
      - label: "Forward compatible"
        description: "Works with old and new"
    multiSelect: false
```

### Recording Format in Cycle Doc

```markdown
## Environment

### Scope
- Layer: Backend
- Plugin: php
- Risk: 65 (BLOCK)  # ← Score format

### Risk Details (BLOCK only)
- Detected keywords: auth, API
- Total score: 65 (auth +60, no duplicates)
- Impact scope: 3-5 files
- External dependency: DB changes
```

## Hooks Check

In Step 1, after checking STATUS.md, verify hooks setup:

```bash
# Check if user has hooks configured
grep -q '"hooks"' ~/.claude/settings.json 2>/dev/null
```

**If hooks are not configured**, show recommendation:

```
Recommended hooks are available at .claude/hooks/recommended.md.
Copy the configuration to ~/.claude/settings.json for:
- --no-verify / rm -rf block
- Test file update reminders
- CLAUDE.md existence check
- Uncommitted changes warning
- Debug statement detection
```

**Do not auto-write to settings.json** (user must opt-in manually).

## Detailed Workflow

### Checking Existing Cycles

```bash
# Find latest Cycle doc
ls -t docs/cycles/*.md 2>/dev/null | head -1
```

**If an active cycle exists**:

```
⚠️ An existing TDD cycle is in progress.

Latest: docs/cycles/20251028_1530_XXX.md

Options:
1. [Recommended] Continue existing cycle
2. Start new cycle (parallel development)

What would you like to do?
```

### Scope (Layer) Confirmation Details

Use AskUserQuestion:

```
Select the scope for this feature:
1. Backend (PHP/Python server-side)
2. Frontend (JavaScript/TypeScript client-side)
3. Both (Full stack)
```

**Plugin Mapping:**

| Layer | Framework | Plugin |
|-------|-----------|--------|
| Backend | Laravel | php |
| Backend | Flask | flask |
| Backend | Django | python |
| Backend | WordPress | php |
| Backend | Generic PHP | php |
| Backend | Generic Python | python |
| Frontend | JavaScript | js |
| Frontend | TypeScript | ts |
| Frontend | Alpine.js | js |
| Both | Laravel + JS | php, js |

**Recording in Cycle doc:**

```markdown
## Environment

### Scope
- Layer: Backend
- Plugin: php
```

### Feature Name Generation

**Guidelines**:
- 3-5 words
- Descriptive suffix like "feature", "implementation"

**Examples**:
| What you want to do | Feature name |
|--------------------|--------------|
| Allow users to log in | User login feature |
| Export data as CSV | CSV export feature |
| Add search functionality | Search implementation |
| Send password reset emails | Password reset feature |

**If unclear**:

```
Please be more specific about the feature name.

Good examples: User authentication, Data search
Bad examples: Feature, New thing, That one
```

## Error Handling

### Not a Git Repository

```
⚠️ This directory is not a Git repository.

Git operations are required at the end of TDD cycle.
Recommend using within a Git repository.

Continue anyway?
```

### Directory Creation Failed

```
Error: Failed to create docs/cycles directory.

Solutions:
1. Check permissions: ls -la ./
2. Create manually: mkdir -p docs/cycles
```

## Project-Specific Customization

### Additional Validations

```bash
# Node.js
if [ ! -f "package.json" ]; then
  echo "Warning: package.json not found"
fi

# Python
if [ ! -f "requirements.txt" ]; then
  echo "Warning: requirements.txt not found"
fi
```

### Extending Cycle Doc Template

Add project-specific sections to `templates/cycle.md`.

## Ambiguity Detection {#ambiguity-detection}

Step 4.8 で実行する仕様曖昧性の検出・解消プロセス。AskUserQuestion による Questioning Protocol で不足情報を選択肢形式で解消する。

### トリガー条件

全 risk level (PASS/WARN/BLOCK) で実行する。ただし BLOCK のリスク質問で既にカバー済みのカテゴリはスキップする。

### 5カテゴリの検出シグナルと質問テンプレート

| カテゴリ | 検出シグナル | 質問例 |
|----------|-------------|--------|
| Data | "export", "import", "CSV", "data" | 対象データ? フォーマット? 件数上限? |
| API | "API", "endpoint", "webhook" | どのAPI? 認証方式? エラー処理? |
| UI/UX | "page", "form", "button", "screen" | どの画面? ユーザーフロー? レスポンシブ? |
| Scope | 曖昧動詞 ("add", "improve", "fix", "update") | どのコンポーネント? 何が変わる? 影響範囲? |
| Edge cases | エラー/制限の明示なし | 失敗時の振る舞い? 空状態? 上限値? |

### AskUserQuestion テンプレート

各カテゴリで検出されたシグナルに基づき、AskUserQuestion で構造化質問を実施:

```yaml
questions:
  - question: "[カテゴリ固有の質問]"
    header: "[カテゴリ名]"
    options:
      - label: "[具体的な選択肢A]"
        description: "[選択肢Aの説明]"
      - label: "[具体的な選択肢B]"
        description: "[選択肢Bの説明]"
    multiSelect: false
```

- 1ラウンド 2-4問
- 検出カテゴリのみ質問（全カテゴリを毎回聞かない）

### Questioning Protocol ルール

| ルール | 内容 |
|--------|------|
| 質問数 | 1ラウンド 2-4問 |
| ラウンド上限 | 最大3ラウンド |
| 3ラウンド後 | 残る曖昧点は「TBD」として記録し次ステップへ |
| スキップ条件 | 20語以上の具体的な記述があるカテゴリはスキップ可 |

### 記録

決定事項をplanファイルのTDD Context末尾に追記:

```markdown
### Ambiguity Resolution
- Data: CSV形式、最大10,000行
- Scope: UserControllerのみ変更
- Edge cases: 空ファイル時はエラーメッセージ表示
```

## Plan File Template {#plan-file-template}

planファイルに記録するTDDコンテキストのテンプレート:

```markdown
## TDD Context

- Workflow: TDD (plan-review → approve → /orchestrate: Cycle doc（PdM か sync-plan）→ RED → GREEN → REFACTOR → REVIEW → COMMIT)
- Cycle doc: 承認後に orchestrate で PdM が docs/cycles/ に作る（sync-plan に任せてもよい）
- Feature: [feature name (3-5 words)]

### Environment
- Layer: [Backend / Frontend / Both]
- Plugin: [php / flask / python / js / ts]
- Risk: [0-100] ([PASS / WARN / BLOCK])
- Language: [version info]
- Dependencies: [key packages]

### Risk Details (BLOCK only)
- [risk interview answers]

### Ambiguity Resolution (if any)
- [category]: [resolution]

## 受け入れ条件

- AC-1: [condition to satisfy]
  - 確かめ方: テスト TC-01

## Recall

（Step 7.2 の `scripts/recall-candidates.sh` 上位候補を助言者形式で記録。候補が無ければ「関連する過去サイクルなし」の 1 行）

### docs/cycles/<file>
- **何が起きたか**: 当時の状況・結果
- **当時の前提**: その判断が依存した前提
- **今回も同じ前提か**: Yes/No と理由

## Plan Review Record

- codex_session_id: [uuid or "" if extraction_failed]
- verdict: [PASS / WARN / BLOCK-overridden]
- reviewed_plan_hash: [sha256、算出法は Step 8 参照]
- findings 要約: [attempt毎の要約]
- review_attempts:
  - {started: [HH:MM], completed: [HH:MM], verdict: [PASS/WARN/BLOCK]}
- plan_presented: [YYYY-MM-DD HH:MM]
- unresolved_blocks: [なし or 列挙]
- override:

## Post-Approve Action

approve後は `/orchestrate` を起動する（プロンプトベースの規律。hook による強制ではない）。orchestrate の中で:
- Cycle doc: PdM が直接作る（Step 8 の記録を転記）
- sync-plan（任意）: Cycle doc の生成を任せるときに使う
- architect（任意）: 設計レビュー（Design Review Gate）+ Post-Transfer Verification（転記検証）

orchestrate の中では、PdM が Cycle doc・テスト・実装を直接書いてよい（委譲は任意）。レビューは実装と別の文脈の敵対的レビューに任せる。
```

この後、plan mode内で探索・設計・Test List定義・QAチェック・Step 8（承認前レビュー）を続行する。

厳密形式: review_attempts は入れ子 `- {started: ...}` を先頭キーとする（date は started 値に内包）。この書式は scripts/gates/pre-red-gate.sh の grep 契約であり書式の自由度を持たない。override は verdict が BLOCK-overridden の場合のみ必須で、テンプレートでは値なしの空欄のままとし、記入時に人間の明示承認の実証跡（ExitPlanMode 承認等）を引用する。テンプレートの空欄をそのままコピーしても pre-red-gate の `^- override: [^ ]` を満たさない（プレースホルダ値による偽の実証跡通過を防ぐため、fence 内は空欄・説明は fence 外の本注記に置く）。

## 受け入れ条件と確かめ方 {#acceptance-criteria}

plan の `## 受け入れ条件` に、条件ごとに確かめ方を書く。決まらない条件を、AI が仮定を置いて進めるのでなく、承認の前に人へ問いとして返すための節。

書式: 条件 1 つにつき 2 行。`- AC-N: <満たすべき条件>` の次の行に、空白 2 つ以上で字下げした `- 確かめ方: <種類>` を 1 行だけ書く。AC-ID は重複させない。節の中で `AC-` から始まるのに上の書式でない行（全角コロン・`*` の箇条書き・字下げ）は BLOCK する。節には AC の行と確かめ方の行だけを書く。`AC-` を持たない文は plan-lint が読まないので、条件にしたいものは必ず `- AC-N:` の形にする。`## Test List` の見出しは `## Test List（注記）` のように後ろに注記があってよく、TC 行は `- [ ] TC-01: …`・`- [X] TC-01: …`・`- [ ] TC-01 (RED): …` のどれでもよい（ID は `TC-` に続く英数字・`_`・間の `-` `.` まで）。

確かめ方の種類は次の 4 つ。

- `テスト TC-01, TC-02`: ID は同じ plan の `## Test List` に `TC-ID:` として実在すること。範囲（`TC-01〜TC-05`）で書かず、1 つずつ並べる
- `` コマンド `<コマンド>` ``: バッククォートで囲んだ空でないコマンド（plan mode では実行しない）
- `人が確認（<何を見るか>）`: 括弧の中が空白だけでないこと
- `未定（問い: <人に聞くこと>）`: 書いてよいが plan-lint は BLOCK し、問いを 1 件 1 行で出す

流す時点: Step 7 の終わり、Codex plan review（Step 8）の前に `bash "<spec の Base directory>/../../scripts/gates/plan-lint.sh" <plan path>` を流す。ここで直せば reviewed_plan_hash がずれない。pre-approve-gate も最後に同じ検査を呼ぶので、飛ばしても承認前に止まる（その時点で直すと hash が変わるため、Step 8 の hash 不一致と同じ手順で戻る）。

未定のとき: BLOCK の `未定の問い` を AskUserQuestion で人に聞き、答えで確かめ方を書き直して plan-lint を流し直す。コードブロックの中の記述と `## Plan Review Record` より後ろは読まれない。

## Forced Recall {#forced-recall}

Step 7.2 で実行する強制想起。Files to Change に挙げた変更予定ファイルに関連する過去 cycle doc を決定論的に提示し、「当時の前提が今回も成立するか」を plan review の検査対象に載せる。pull 型検索（問い合わせ待ち）ではなく、ワークフロー固定点で必ず発火させる。

### 実行

```bash
bash "<spec の Base directory>/../../scripts/recall-candidates.sh" . <変更予定ファイル...>
```

データソースは既存のもののみ: `git log --name-only`（共変更）+ Cycle-Doc トレーラー（確定リンク優先）。ハブファイル（多数の cycle doc に共変更リンクするファイル）は寄与を IDF 相当で減衰させる — 減衰は**入力ファイル間の相対重み**として働くため、通常の入力（Files to Change の複数ファイル）では葉ファイル由来の候補がハブ由来より優先され、直近サイクルへの縮退を防ぐ。単一のハブファイルのみを入力した場合は全候補が同点となり新しい順の提示になる（仕様上の許容挙動。miss が計測されたら拡張判断の対象）。出力は `score<TAB>docs/cycles/<path>` の上位候補（既定 5 件、score 降順・新しい順 tie-break）。0 件なら stdout 空 + exit 0。

### 上位候補の読み方

各候補 cycle doc の **Retrospective / Codify Decisions / DISCOVERED** を中心に読み、当時何を学び・何を保留したかを掴む。

### 記録形式（助言者形式）

上位候補を plan の `## Recall` に記録する。候補が無ければ次の 1 行のみ:

```
関連する過去サイクルなし
```

候補がある場合、各 doc につき 3 点セットで記録する:

```
### docs/cycles/<file>
- **何が起きたか**: 当時の状況・結果の要約
- **当時の前提**: その判断が依存した前提
- **今回も同じ前提か**: Yes/No と理由
```

**助言者原則**: 過去の失敗を「今後も禁止」として書かない。想起は今回の判断材料であって恒久ルールへの昇格ではない（過剰保守化の防止）。

## Upstream Consistency Check {#upstream-check}

### 手順

1. 上流ドキュメント検出:
   ```bash
   ls *requirements*.md docs/*requirements*.md ROADMAP.md docs/ROADMAP.md 2>/dev/null
   ```
2. 検出されたファイルを読み、planの設計方針との矛盾を確認
3. 矛盾がある場合、planの `## Upstream References` セクションに理由を明記:
   ```markdown
   ## Upstream References
   - ROADMAP.md Phase 11.10 と異なる点: [理由]
   - requirements.md の制約Xを緩和: [理由]
   ```
4. 上流ドキュメントが存在しない場合はスキップ（記録不要）

### 確認観点

| 観点 | 内容 |
|------|------|
| 用語一致 | 上流の用語と plan の用語が一致しているか |
| スコープ整合 | 上流で定義されたスコープの範囲内か |
| 優先度整合 | 上流の優先度と矛盾していないか |
| 制約尊重 | 上流の技術的制約を無視していないか |

## Constitution Check {#constitution-check}

プロジェクトの存在意義・原則と設計方針の整合性を確認する。

### 憲法ドキュメント検出

```bash
ls CONSTITUTION.md AGENTS.md CLAUDE.md README.md 2>/dev/null | head -1
```

優先度: CONSTITUTION.md > AGENTS.md > CLAUDE.md > README.md
最初に見つかったものを「憲法」として扱う。見つからなければスキップ。

### 確認観点

| 観点 | 内容 |
|------|------|
| Goal整合 | 設計がプロジェクトのGoalに貢献するか |
| Non-Goal違反 | Non-Goalsに該当する変更を含んでいないか |
| 原則遵守 | 原則（例: AI-first, 決定論的ゲート）に反していないか |
| 責務境界 | Human vs AI の責務を侵害していないか |

### 記録

矛盾がある場合、plan の `## Upstream References` に追記:

```markdown
## Upstream References
- CONSTITUTION.md 原則6に反する点: テキストルールで手順を強制 → hookベースのゲートに変更
```

矛盾がなければ記録不要（デフォルトで整合と見なす）。

## Gotchas

| # | 症状 | 原因 | 対策 |
|---|------|------|------|
| G-01 | plan mode外で実行エラー | spec はplan mode専用 | 案内して終了 |
| G-02 | Post-Approve Actionセクション書き忘れ | auto-orchestrate不発 | Step 6テンプレート確認 |
| G-03 | 既存cycle無視で新規spec開始 | Step 3チェックスキップ | ls -t docs/cycles/*.md |
| G-04 | CONSTITUTION整合性チェック省略 | Step 7.1の省略 | Upstream Referencesに記録 |
| G-05 | Version Gate失敗 | onboard未実行 | onboard先行実行案内 |
