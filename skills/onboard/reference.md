# TDD Onboard Reference

## Step 1: プロジェクト分析

### 検出コマンド

```bash
ls artisan 2>/dev/null          # Laravel
ls app.py wsgi.py 2>/dev/null   # Flask
ls wp-config.php 2>/dev/null    # WordPress
ls composer.json package.json pyproject.toml 2>/dev/null
```

### 1.1 フレームワーク検出

| 検出対象 | フレームワーク |
|---------|--------------|
| `artisan` | Laravel |
| `app.py` または `wsgi.py` | Flask |
| `manage.py` + django依存 | Django |
| `wp-config.php` | WordPress |
| 上記以外 | Generic |

### 1.2 パッケージマネージャ検出

| 検出対象 | パッケージマネージャ |
|---------|-------------------|
| `composer.json` | Composer (PHP) |
| `poetry.lock` | Poetry (Python) |
| `uv.lock` | uv (Python) |
| `package.json` | npm/yarn/pnpm |

### 1.3 テストツール検出

| FW | Test | Coverage | Lint | Fmt |
|----|------|----------|------|-----|
| Laravel | PHPUnit/Pest | `php artisan test --coverage` | PHPStan | Pint |
| Flask | pytest | `pytest --cov` | mypy | black |
| Django | pytest | `pytest --cov` | mypy | black |
| WordPress | PHPUnit | `phpunit --coverage-text` | PHPStan | WPCS |

### 1.4 symlink 検出

AGENTS.md / CLAUDE.md が symlink の場合、Write で symlink 先を破壊する危険がある。ファイル操作の前に検出する。

```bash
# symlink チェック
[ -L AGENTS.md ] && echo "AGENTS.md is symlink -> $(readlink AGENTS.md)"
[ -L CLAUDE.md ] && echo "CLAUDE.md is symlink -> $(readlink CLAUDE.md)"
```

#### symlink 検出時のユーザー確認フロー

symlink を検出した場合、AskUserQuestion で以下を確認:

1. **symlink 先を表示**: `readlink -f <file>` でリンク先の絶対パスを提示
2. **選択肢を提示**:
   - (A) symlink を解除してローカルコピーに変換: `cp --remove-destination "$(readlink AGENTS.md)" AGENTS.md`
   - (B) symlink 先を直接編集（リンク先の他プロジェクトにも影響する旨を警告）
   - (C) onboard を中止

> sync-skills の Case 4 (Conflict → Ask user) パターンと同様。ユーザー判断なしに symlink を操作しない。

### 1.6 プロジェクト型検出

プロジェクトのディレクトリ構造から型を検出し、CONSTITUTION.md テンプレートの選択に使用する。

#### 検出コマンド

```bash
[ -d skills ] || [ -d agents ] && TYPE_SKILLS=1
[ -d src ] && ([ -d public ] || [ -d pages ] || [ -d app ]) && TYPE_APP=1
[ -f main.rs ] || [ -f cli.py ] || [ -d bin ] && TYPE_CLI=1
[ -d models ] || [ -d data ] || [ -d notebooks ] || [ -d experiments ] && TYPE_DATA=1
```

#### 型検出シグナルテーブル

| 検出シグナル | 型 |
|---|---|
| skills/, agents/ | Skills |
| src/ + public/pages/app/ | App |
| main.rs, cli.py, bin/ | CLI |
| models/, data/, notebooks/, experiments/ | Data/ML |
| 複数該当 | 混合型 |
| どれにも該当しない | Generic（共通骨格のみ） |

Step 2 で AskUserQuestion により型を確認する。

### 1.5 プロジェクト状態判定

#### 検出シグナル

| # | シグナル | チェック方法 |
|---|---------|-------------|
| 0 | AGENTS.md 存在 | `[ -f AGENTS.md ]` |
| 1 | CLAUDE.md 存在 | `[ -f CLAUDE.md ]` |
| 2 | TDD セクション | CLAUDE.md/AGENTS.md 内に `## TDD Workflow` or `## Quick Commands` |
| 3 | .claude/rules/ | `[ -d .claude/rules ]` |
| 4 | .claude/hooks/ | `[ -d .claude/hooks ]` |
| 5 | docs/STATUS.md | `[ -f docs/STATUS.md ]` |

#### モード分類マトリクス

| モード | CLAUDE.md | AGENTS.md | TDDセクション | rules | STATUS |
|-------|-----------|-----------|-------------|-------|--------|
| `fresh` | なし | なし | - | - | - |
| `existing-no-tdd` | いずれかあり | いずれかあり | なし | なし | なし |
| `dev-crew-installed` | - | - | いずれかあり | - | - |

#### 分類ロジック

```bash
if [ ! -f CLAUDE.md ] && [ ! -f AGENTS.md ]; then
  MODE="fresh"
elif grep -q "TDD Workflow\|Quick Commands" CLAUDE.md AGENTS.md 2>/dev/null || \
     [ -d .claude/rules ] || [ -f docs/STATUS.md ]; then
  MODE="dev-crew-installed"
else
  MODE="existing-no-tdd"
fi
```

> **Note**: AGENTS.md のみ存在するケース（CLAUDE.md なし）は `existing-no-tdd` に分類される。`fresh` は両ファイルとも不在の場合のみ。layout判定（`agents-md-first` / `claude-md-only` / `none`）はモード分類と直交する別軸。

#### dev-crew-installed 時の個別アーティファクト不足検出

```bash
# 各アーティファクトの存在チェック
MISSING=()
[ -f AGENTS.md ] || MISSING+=("AGENTS.md")
grep -q "TDD Workflow" CLAUDE.md AGENTS.md 2>/dev/null || MISSING+=("TDD Workflow section")
[ -d .claude/rules ] || MISSING+=(".claude/rules/")
[ -d .claude/hooks ] || MISSING+=(".claude/hooks/")
[ -f docs/STATUS.md ] || MISSING+=("docs/STATUS.md")
```

不足アーティファクトのリストを Step 2 で提示し、補完範囲をユーザーに確認する。

---

### Step 2 補足: モード別確認項目

#### fresh モード

- プロジェクト目的の確認（AskUserQuestion: 「このプロジェクトは何を実現するためのものですか？（1-2文で）」）
- フレームワーク・パッケージマネージャの確認

#### existing-no-tdd モード

- AGENTS.md Overview にプロジェクト目的記述がなければ、freshモードと同様に質問
- 既存 CLAUDE.md のカスタムセクション一覧を表示
- マージ方針の確認（TDDセクション追加 / 上書き）
- セクション合計が6を超える場合は警告を表示

#### dev-crew-installed モード

- Overview の `${PROJECT_PURPOSE}` 有無チェック（不在なら追加提案）
- 検出結果サマリー（存在/不足アーティファクト一覧）
- **セクション差分検出**: 現在のファイル内容とテンプレートをセクション単位で比較し、差分を表示
- 更新範囲の確認:
  - TDDセクションのリフレッシュ（テンプレート最新化）
  - 不足アーティファクトの補完
  - rules/ ファイルの更新

##### セクション差分検出チェック項目

以下のセクションをテンプレートと比較し、差分の有無を報告:

| # | 対象ファイル | セクション | 比較内容 |
|---|-------------|-----------|---------|
| 1 | AGENTS.md | TDD Workflow | Workflow 行に Codex plan review の記述があるか。Workflow 行が新しいテンプレートの流れ（orchestrate の括弧の中が Cycle doc から始まる）と同じか。旧い表記なら上書きを提案 |
| 2 | AGENTS.md | Quick Commands | テスト・カバレッジコマンドが最新か |
| 3 | CLAUDE.md | AI Behavior Principles | テンプレートとの内容差分 |
| 4 | CLAUDE.md | Codex Integration | Codex Integration セクションの有無チェック（不在なら追加候補） |
| 5 | CLAUDE.md | Post-Approve Action | Post-Approve Action 形式が plan ファイルに含まれているか |

---

## Step 3: docs/ 構造

`docs/README.md` と `docs/STATUS.md` を作成。STATUS.md は commit で自動更新される。

---

## Step 4: CONSTITUTION.md + AGENTS.md + CLAUDE.md 生成

### CONSTITUTION.md 生成

**生成順序**: CONSTITUTION.md → AGENTS.md → CLAUDE.md（Layer 0 が最上位）

#### モード別 CONSTITUTION 動作

| モード | CONSTITUTION 動作 |
|---|---|
| fresh | テンプレートから新規生成 |
| existing-no-tdd | 不在なら生成、既存あればスキップ |
| dev-crew-installed | 存在チェック → 不在なら生成提案、既存ありなら更新提案 |

#### migration 支援（dev-crew-installed モード）

1. `ls philosophy.md design_philosophy.md PHILOSOPHY.md docs/PHILOSOPHY.md 2>/dev/null` で既存ファイルスキャン
2. CLAUDE.md 肥大化検出（200行超 → 分離提案）
3. 検出結果を AskUserQuestion で報告し CONSTITUTION 生成を提案

#### 共通骨格テンプレート（5章、全型共通）

```markdown
# CONSTITUTION

## 1. One Sentence

[TBD]

## 2. Goal / Non-Goals

### Goals
- [TBD]

### Non-Goals
- [TBD]

## 3. Human vs AI 責務

| 領域 | Human | AI |
|------|-------|----|
| [TBD] | [TBD] | [TBD] |

## 4. Source of Truth (5-Layer)

| Layer | File | Role |
|-------|------|------|
| 0 | CONSTITUTION.md | Why（存在意義・原則） |
| 1 | AGENTS.md | What（技術スタック・ワークフロー） |
| 2 | CLAUDE.md | How（AI振る舞い・委譲の目安） |
| 3 | docs/ | Detail（設計・ADR・サイクル） |
| 4 | Code | Truth（実装が最終的な真実） |

## 5. 変更ポリシー

- CONSTITUTION.md の変更は Human の承認が必要
- 変更時は理由を Git コミットメッセージに記録する
- 他のレイヤーとの矛盾が生じた場合、上位レイヤーが優先
```

#### 型別拡張章テンプレート

**Skills 型**:

```markdown
## 6. 前提

- [TBD]

## 7. 原則

- [TBD]

## 8. Quality Standards

| Metric | Target |
|--------|--------|
| [TBD] | [TBD] |
```

**App 型**:

```markdown
## 6. Domain Boundaries

- [TBD]

## 7. Product Principles

- [TBD]
```

**CLI 型**:

```markdown
## 6. Detection Philosophy

- [TBD]

## 7. Severity/Confidence Policy

- [TBD]

## 8. Scope Boundaries

- [TBD]
```

**Data/ML 型**:

```markdown
## 6. Data Integrity Principles

- [TBD]

## 7. Model Evaluation Philosophy

- [TBD]

## 8. Decision Boundaries

- [TBD]
```

**Generic 型**: 共通骨格のみ（拡張章なし）。

**混合型**: 検出された型の拡張章を組み合わせる。章番号は連番で振り直す。

---

## AGENTS.md + CLAUDE.md 生成

### Two-File Model

AGENTS.md と CLAUDE.md は役割が異なる:

- **AGENTS.md** = cross-tool 情報。他のAIツール（Codex, Copilot等）でも利用可能な、プロジェクトの技術スタック・テストコマンド・ワークフロー等を記載する。
- **CLAUDE.md** = Claude固有設定。`@AGENTS.md` import で cross-tool 情報を取り込みつつ、Claude Code 専用の振る舞い原則（PdMロール、委譲の目安等）を追加する。

この2ファイルモデルにより、Claude以外のツールもAGENTS.mdからプロジェクト情報を読み取れる。

### AGENTS.md マージ戦略 (最大5セクション)

| セクション | 戦略 |
|-----------|------|
| Overview (Tech Stack含む) | 既存を保持、Tech Stack部は新規で上書き |
| Quick Commands | 新規で上書き |
| TDD Workflow | 新規で上書き |
| Quality Standards | 新規で上書き |
| Project Structure | 条件付き: 自動検出成功時のみ生成 |
| カスタムセクション | 既存を保持 |

### CLAUDE.md マージ戦略 (最大3セクション)

| セクション | 戦略 |
|-----------|------|
| `@AGENTS.md` import | 先頭行に配置（必須） |
| AI Behavior Principles | 新規で上書き |
| Codex Integration | 新規で上書き（Codex 利用可能時） |
| カスタムセクション | 既存を保持 |

CLAUDE.md テンプレート先頭:

```markdown
@AGENTS.md

# ${PROJECT_NAME} (Claude Code Extensions)
```

### モード別マージ詳細

#### fresh モード

AGENTS.md + CLAUDE.md をテンプレートから生成。

#### existing-no-tdd モード

1. `cp CLAUDE.md CLAUDE.md.bak` でバックアップ（CLAUDE.md存在時）
2. `cp AGENTS.md AGENTS.md.bak` でバックアップ（AGENTS.md存在時）
3. 既存ファイルの H2 セクション一覧を列挙（存在するファイルのみ）
4. AGENTS.md: cross-tool必須セクション（Quick Commands, TDD Workflow, Quality Standards）を追加（不在時は新規生成）
5. CLAUDE.md: `@AGENTS.md` import + AI Behavior Principlesを追加（不在時は新規生成）
6. セクション数チェック: AGENTS.md > 5 の場合は統合を提案（警告表示）
7. Deletion Test を実施

#### dev-crew-installed モード

1. `cp CLAUDE.md CLAUDE.md.bak` でバックアップ
2. `cp AGENTS.md AGENTS.md.bak` でバックアップ（AGENTS.md存在時）
3. テンプレートとの差分チェック（各セクション単位）
4. 差分ありのセクションのみ更新提案を表示
5. 各セクション個別に承認/スキップを確認
6. 不足アーティファクト（rules, hooks, STATUS.md）を補完

##### 更新提案の具体的チェック項目

Step 2 のセクション差分検出結果に基づき、以下を具体的にチェック:

| # | チェック項目 | 対象 | 判定基準 |
|---|-------------|------|---------|
| 1 | Post-Approve Action 形式チェック | CLAUDE.md / plan テンプレート | `## Post-Approve Action` セクションが plan テンプレートに存在し、compact-safe 注記があるか |
| 2 | Workflow 行の plan-review / approve 順序更新チェック | AGENTS.md TDD Workflow | Workflow 行が `plan-review → approve` を含む最新版（plan review が承認前）か確認し、旧表記（`sync-plan → plan-review`）ならマージ戦略テーブル通り TDD Workflow セクションをテンプレートで新規で上書き提案 |
| 3 | Codex Integration セクション有無チェック | CLAUDE.md | `## Codex Integration` セクションが存在するか。不在なら追加提案（テンプレートから生成） |
| 4 | sync-skills ガイダンス有無 | CLAUDE.md / AGENTS.md | Codex 連携時の sync-skills 実行案内があるか |
| 5 | Quick Commands 上書きチェック | AGENTS.md Quick Commands | コマンド差分があればマージ戦略テーブル通り Quick Commands セクションをテンプレートで新規で上書き提案 |
| 6 | TDD Workflow sync-plan 固定表記の更新チェック | AGENTS.md TDD Workflow | orchestrate の括弧の中が sync-plan から始まる旧い表記なら、新しいテンプレート（Cycle doc から始まる。sync-plan は任意）で TDD Workflow セクションの上書きを提案。sync-plan を足す提案はしない |

差分がないセクションは更新提案を出さない（不要な変更を避ける）。差分があるセクションのみユーザーに提示し、個別に承認を得る。

### AGENTS.md 必須セクション

${PROJECT_NAME}, Overview (Tech Stack含む), Quick Commands (${TEST_COMMAND}, ${COVERAGE_COMMAND}),
TDD Workflow, Quality Standards。
Project Structure は自動検出成功時のみ追加 (最大5セクション)。

#### AGENTS.md テンプレートガイダンス

- **Overview セクション**: `## Overview` に `${PROJECT_PURPOSE}` を記述する。AIの north star として機能し、ドリフト時の回帰先となる。テンプレート: `## Overview\n\n${PROJECT_PURPOSE}\n\n### Tech Stack\n...`
- **Start Here セクション**: AGENTS.md 冒頭に「Start Here」セクションを配置し、新規参入者が最初に読むべきドキュメント（CONSTITUTION.md等）と、STATUS.md/cycles/ での現在の作業状況確認を案内する。
- **テストコマンド**: Quick Commands には具体的な実行コマンドを記載する。シェルテストの場合は `for f in tests/test-*.sh; do bash "$f"; done` パターンを推奨。フレームワーク固有のコマンド（`php artisan test`, `pytest` 等）と併記する。
- **派生数値は doc に書かない**: AGENTS.md や STATUS.md にスキル数・エージェント数等の数値カウントを書かない。ファイルシステムから導出できる事実を doc に転記すると、変更のたびに追随更新が必要になり、更新が漏れても読み手が実在しないため誰も drift に気づけない。必要な場合は実ファイルから導出するコマンド（例: `find skills -mindepth 1 -maxdepth 1 -type d | wc -l`）を案内する。
- **Migration note**: ドキュメントが移行中の場合、冒頭に migration note を記載する。例: `> docs are in migration. [CONSTITUTION.md](CONSTITUTION.md) is authoritative when other docs disagree.`
- **TDD Workflow セクション**: 以下のリテラルテンプレートをそのまま使用する（表記ブレ防止）:

```markdown
## TDD Workflow

\```
spec → plan-review → approve → /orchestrate (Cycle doc → pre-red-gate → RED → GREEN → REFACTOR → REVIEW → cycle-retrospective → pre-commit-gate → COMMIT)
\```

Cycle docs: `docs/cycles/YYYYMMDD_HHMM_<topic>.md`

### Post-Approve Action

plan review（Claude 設計レビュー + Codex利用可能時は competitive review）は承認前の spec 内（Step 8）で完了済み。Plan mode を抜けたら `/orchestrate` を起動する（プロンプトベースの規律。hook による強制ブロックではない）。orchestrate の中では、PdM が Cycle doc・テスト・実装を直接書いてよい（委譲は任意）。レビューは実装と別の文脈の敵対的レビューに任せる。
```

### CLAUDE.md 必須セクション

`@AGENTS.md` import, AI Behavior Principles, Codex Integration (最大3セクション)。

以下は AI Behavior Principles テンプレート:

```markdown
## AI Behavior Principles

### Role: PdM (Product Manager)

計画・調整・確認を担う。Cycle doc・テスト・実装は直接書いてよい。レビューは自分でせず、実装と別の文脈の敵対的レビューに任せる。

### Mandatory: AskUserQuestion

曖昧な要件は全てヒアリング。

### Delegation（任意）

委譲は任意。大きい変更・並行で速くなる作業・文脈を分けたい調査は、red-worker（テスト）/ green-worker（実装）/ architect（設計）に委譲してよい。委譲するときは CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 → Agent Teams、それ以外 → Subagent。曖昧なら AskUserQuestion で確認。

## Reviewer Policy

reviewer が走るモデルは `.claude/dev-crew.json` の `review_policy` で設定する:

- **self**（既定）: orchestrator（自身）が現在動いているモデルと同じ tier で reviewer を走らせる。「reviewer が executor より弱い」逆立ちを避けたい場合の既定選択
- **upper**（明示モデル指定、例 `sonnet`/`opus`/`fable`）: reviewer 専用に固定モデルを指定する
- **peer**（Codex 等の別ベンダー）: `review_policy` とは直交。code mode の REVIEW は敵対的レビュー 1 回で、Codex が利用可能なら Codex を既定のレビュー役にし、不在・失敗時は adversarial-reviewer が代行する（review_policy は plan review のパネルに効く）
- **HIGH tier のみ上位モデルへエスカレーション**したい場合は `escalate_high_to` を設定する（例 `"opus"`）。`null` なら escalation なし

詳細: `rules/review-triage.md`（risk tier × model tier 合成）/ `skills/review/reference.md`（review_policy 解決規則）。

### CLAUDE.md コンテンツ判定基準

#### 書くべきもの

- コードから推測不能なコマンド・規約・ゴッチャ
- プロジェクト固有のワークフロー
- 環境セットアップの前提条件

#### 書くべきでないもの

- 言語の標準規約（リンターで強制できるもの）
- 一般的なベストプラクティス（platitude: 陳腐な決まり文句）
- タスク固有の一時的な指示

#### アンチパターン

| パターン | 問題 |
|---------|------|
| 詰め込み (overstuffing) | 指示数 ~200 超で全体の遵守率が低下 |
| リンター代替 (linter substitute) | フォーマットルールは静的解析に任せる |
| `/spec` 出力そのまま使用 | 不要な情報が多く含まれる |
| 禁止のみで代替なし (prohibition-only) | 「何をすべきか」を書く |
| IMPORTANT/YOU MUST の乱用 | 強調は少数に限定。多用で効果が薄れる |

#### Deletion Test

生成後、各行について「この行を削除したら Claude が間違うか?」を確認。No なら削除候補。
```

#### CLAUDE.md テンプレートガイダンス

- **Codex Integration セクション**: Codex が利用可能なプロジェクトでは、以下のリテラルテンプレートをそのまま使用する（auto-orchestrate トリガー行を含む）:
- **Skills trigger table は不要**: CLAUDE.md にスキルのトリガーワード一覧テーブルを書かない。スキルの `SKILL.md` に `description` フィールドがあり、Claude Code のプラグインシステムが自動でマッチングする。trigger table は陳腐化しやすく、メンテナンスコストが高い。

Codex Integration リテラルテンプレート:

```markdown
## Codex Integration

- `codex exec --sandbox read-only "<prompt>" < /dev/null`: 非対話実行
- `codex exec --sandbox read-only resume <session-id> "<prompt>" < /dev/null`: セッション継続
- フラグは `resume` より前に置く（後ろに置くと rc=2）。`< /dev/null` を外すと stdin 待ちでハングする
- `codex review` は使わない

**Auto-orchestrate after plan approve**: The `## Post-Approve Action` section in plan files persists in compressed context after compact. This triggers /orchestrate automatically after compact + accept edits on transition.
```

#### Codex セットアップガイダンス

- **sync-skills**: プロジェクトで dev-crew プラグインを使用している場合、Codex が dev-crew のスキル定義を参照できるよう、`sync-skills` でスキル情報を AGENTS.md に同期する。Codex は Claude Code プラグインを直接読めないため、この同期が必要。
- **Codex セッション作成**: 初回は `codex exec --sandbox read-only "review plan <planファイルパス>" < /dev/null` で新規セッションを作成する。以降は `codex exec --sandbox read-only resume <session-id> "指示" < /dev/null` でセッションを継続し、Context Cache を活用する（この read-only 継続は承認前 plan review セッション限定。Codex はレビューにだけ使う）。

### Migration from Single-CLAUDE.md

既存プロジェクトが CLAUDE.md のみ（claude-md-only レイアウト）の場合のマイグレーション手順:

1. `existing-no-tdd` モード: onboard が AGENTS.md を新規生成し、CLAUDE.md から cross-tool セクション（Tech Stack, Quick Commands, TDD Workflow, Quality Standards）を AGENTS.md に移動。CLAUDE.md 先頭に `@AGENTS.md` import を追加。
2. `dev-crew-installed` モード: 既存 CLAUDE.md の TDD 関連セクションを AGENTS.md に分離。CLAUDE.md は `@AGENTS.md` import + AI Behavior Principles + Codex Integration（利用可能時）に簡素化。
3. いずれのモードでも `cp CLAUDE.md CLAUDE.md.bak`（AGENTS.md存在時は `cp AGENTS.md AGENTS.md.bak` も）で事前バックアップを取得。

---

## Step 5: 階層CLAUDE.md推奨

| 制約 | 基準 |
|------|------|
| 深さ制限 | 第1階層まで（tests/, src/, docs/） |
| サイズ制限 | 各30-50行以内 |
| 合計予算 | 全CLAUDE.md合計 500行以内目安 |

推奨: tests/CLAUDE.md, src/CLAUDE.md, docs/CLAUDE.md。サブディレクトリは非推奨。

### @ import

CLAUDE.md から `@docs/architecture.md` のように外部ファイルを参照可能（5階層まで再帰）。大きなドキュメントを CLAUDE.md 外に分離し、必要時のみ読み込ませるために活用する。

---

## Step 6: .claude/ 構造（決定論的ブロック・hookテンプレート配布）

core の `rules/*.md` 全ファイルを `.claude/rules/` に identical mirror (drift は [validation.md](validation.md) の #5 の比較コマンドで検証。`local-*.md` は対象外。下記 local- rules) + `.claude/hooks/recommended.md` を Read してコピー (--no-verify + rm -rf ブロック、no-verify-guard.sh による決定論的ブロック)。

### ファイル単位の差分チェック

| ファイル | 不在時 | 存在時 |
|---------|--------|--------|
| `.claude/dev-crew.json` | 作成 | バージョン差分あれば更新確認 |
| `.claude/dev-crew.json` の `review_policy` | 作成（既定 `self`/`null`） | presence-check: `jq -e '.review_policy.reviewer_model' .claude/dev-crew.json` |
| `.claude/rules/*.md` (all from `rules/*.md`) | 作成 | `rules/*.md` と identical mirror。drift は validation.md の #5 の比較コマンドで検出。`local-*.md` は対象外（下記 local- rules） |
| `.claude/hooks/recommended.md` | 作成 | 内容差分あれば更新確認 |

既存ファイルの更新時は差分を表示し、個別に承認を得る。`.claude/rules/<name>.md` の差分に導入先独自の行があれば、置き換える前に `local-<name>.md` へ移すよう案内する。2-way diff では導入先の追記と上流の変更・削除を区別できないので、どの行を移すかはユーザーが判断する。

### 廃止した rule の削除

本体で廃止した rule は、mirror の同期では導入先から消えない。同期の後に次を流す:

```bash
bash "<onboard の Base directory>/../../scripts/rules-retired.sh" . "<onboard の Base directory>/../.."
```

rc 0 で終わったときだけ、出た行を候補として見せる（rc 2 のときは何も消さず、エラーを報告する）。「上流に無い」だけでは候補にならないので、導入先独自の rule と `local-*.md` は出ない。

- `same`（本体の過去のどれかの版と同じ。導入先は手を加えていない）: 一覧にして承認を取り、消す
- `modified`（本体のどの版とも違う。導入先が手を加えている）: `<onboard の Base directory>/../../docs/archive/rules-retired/<名前>`（廃止の直前の版）との差分を見せ、導入先の独自の行を `local-<名前>` に移すかを尋ねる。移すときは、同名の local- があればその本文と `paths:` を保ったまま末尾に足し、無ければ移行元の `paths:` を引き継いで作る。移した後に元を消す。既存の local- と移行元で paths: が違うときは、足すと適用される範囲が変わるので移さずに報告する。移さないと答えたとき、移行先がリンクのとき、書き込みに失敗したときは元を残す（残したファイルは `paths:` のとおりに自動で読み込まれ続ける）
- `link`（途中か末端がリンク）: 触らず報告する

### local- rules（導入先独自の rule）

mirror は次の onboard で本体の版に置き換わるため、導入先独自の条項を mirror ファイルに書くと消える。独自の条項は `.claude/rules/local-<name>.md` に置く。

- 命名: 本体 rule を補足する条項は `local-<本体と同じ名前>.md`。対応する本体 rule がない独自 topic は `local-<topic>.md` とし、scope は codify-insight の Rule Tier Contract どおりに決める（always は `paths:` なし）
- scope: 補足先の本体 rule に `paths:` があれば同じ値、なければ frontmatter なし（always）。補足が本体より広く／狭く読み込まれないようにする
- 通常の同期では `local-*.md` を作成・上書き・削除しない

### path targeting rules

rules ファイルの paths フロントマターで、特定パスにのみ適用されるルールを作成可能:

```markdown
---
paths: tests/**
---
テストファイルではモックを優先し、外部APIを直接呼ばない。
```

### dev-crew.json 生成手順

`.claude/dev-crew.json` を生成し、`dev_crew_version` + `review_policy`（reviewer のモデル方針、既定 `self`）を記録する。

```bash
PLUGIN_VERSION=$(jq -r '.plugins["dev-crew@dev-crew"][0].version // "unknown"' ~/.claude/plugins/installed_plugins.json 2>/dev/null)
cat > .claude/dev-crew.json << EOF
{
  "dev_crew_version": "${PLUGIN_VERSION:-unknown}",
  "review_policy": {
    "reviewer_model": "self",
    "escalate_high_to": null
  }
}
EOF
```

review_policy の詳細（allowlist・self 解決規則・HIGH escalation）は `rules/review-triage.md` + `skills/review/reference.md` の review_policy 解決規則節を参照。生成された `.claude/dev-crew.json` の `review_policy` 存在は下記「ファイル単位の差分チェック」/ Generated Files Validation（presence-check）で確認する。

---

## Step 7: Pre-commit Hook確認

| ツール | パス |
|--------|------|
| husky | `.husky/pre-commit` |
| native | `.git/hooks/pre-commit` |
| pre-commit framework | `.pre-commit-config.yaml` |

hookなし → セットアップ推奨。

---

## Step 8: 初期Cycle doc

spec スキルの [templates/cycle.md](../spec/templates/cycle.md) をベースに `docs/cycles/YYYYMMDD_0000_project-setup.md` を作成。

### Cycle doc命名規約

| 要素 | 規約 | 例 |
|------|------|-----|
| ファイル名 | `YYYYMMDD_HHMM_<feature-name>.md` | `20260323_2324_phase30-directory-structure.md` |
| YYYYMMDD | 日付 (ゼロ埋め) | `20260323` |
| HHMM | 時刻 (24h, ゼロ埋め) | `2324` |
| feature-name | kebab-case 識別子 | `phase30-directory-structure` |

検証: `tests/test-directory-structure.sh` で自動チェック。

---

## 変数一覧

| 変数名 | 例 | フォールバック |
|--------|-----|-------------|
| `${PROJECT_NAME}` | my-app | ディレクトリ名 |
| `${PROJECT_PURPOSE}` | 競馬予想の自動配信システム | `[要設定]` |
| `${BACKEND_LANGUAGE}`, `${BACKEND_FRAMEWORK}`, `${BACKEND_PLUGIN}` | PHP, Laravel, php | `[要設定]` |
| `${FRONTEND_LANGUAGE}`, `${FRONTEND_FRAMEWORK}`, `${FRONTEND_PLUGIN}` | TypeScript, Vue, ts | `[要設定]` |
| `${TEST_TOOL}`, `${TEST_COMMAND}` | PHPUnit, `php artisan test` | `[要設定]` |
| `${COVERAGE_COMMAND}` | `php artisan test --coverage` | `[要設定]` |
| `${STATIC_ANALYSIS}`, `${FORMATTER}` | PHPStan, Pint | `[要設定]` |

---

## エラーハンドリング

| 状況 | 対応 |
|------|------|
| フレームワーク検出失敗 | AskUserQuestion → 回答なければ `[要設定]` プレースホルダー |
| Project Structure 検出失敗 | セクションごと省略 |
| 既存 CLAUDE.md あり | バックアップ + マージ確認 |
| AGENTS.md マージ失敗 | `cp AGENTS.md.bak AGENTS.md` で復旧。.bakファイルはonboard開始時に自動作成される |
| CLAUDE.md/AGENTS.md 誤編集 | `cp <file>.bak <file>` で .bak から復旧。.bak が無い場合は `git checkout -- <file>` で復元 |
| .bak ファイル不在 | `git log --oneline <file>` で直近コミットを確認し `git checkout <hash> -- <file>` で復旧 |
| poetry/uv 判別不可 | ユーザーに確認 |

---

## メンテナンスガイド

### Feedback Loop

Claude が誤った動作をしたら: 誤りを修正 -> 再発防止ルールを CLAUDE.md に追加 -> git commit。この繰り返しで CLAUDE.md が進化する。

### 定期レビュー

数週間ごとに `/memory` で CLAUDE.md を監査し、陳腐化した指示を削除する。コードベースの変化に合わせて CLAUDE.md も更新すること。

---

## sync-skills 誘導 {#sync-skills-prompt}

Step 9 完了メッセージ表示後に実行するオプショナルなCodex連携誘導。

### 条件

| # | チェック | 結果 | アクション |
|---|---------|------|-----------|
| 1 | `command -v codex` | 不在 | スキップ |
| 2 | `.agents/skills/` 存在 | 存在する | スキップ（同期済み） |
| 3 | 上記両方クリア | - | AskUserQuestion で確認 |

### プロンプト

AskUserQuestion:
「Codexがインストールされていますが、.agents/skills/ が未作成です。
Codex用にスキルを同期しますか？（sync-skillsを実行します）」

### 実行

ユーザーOK → `Skill(dev-crew:sync-skills)` を実行。
ユーザーNo → スキップして完了。
