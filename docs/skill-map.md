# Skill Map

> Authority: [CONSTITUTION.md](CONSTITUTION.md) のフロー図が正。このドキュメントはスキル/エージェント/ゲートの実装リファレンス。

## TDD Workflow Skills

| Phase | Skill/Gate | Primary | Fallback | Notes |
|-------|-----------|---------|----------|-------|
| 設計 | spec | Claude | - | 曖昧性検出内蔵 |
| plan review | review --plan | Codex | Claude | competitive |
| Cycle doc生成 | PdM（直接）/ sync-plan（任意） | Claude | - | sync-plan は agent |
| **pre-red-gate.sh** | **(決定論的)** | **script** | **-** | Cycle doc存在・Plan Review記録の必須項目と hash を検証（sync-plan の実行は求めない） |
| テスト作成 | red | Claude | - | |
| テスト静的解析 | exspec | (tool) | skip | 未インストール時skip |
| 実装 | green | Claude | - | |
| 品質改善 | refactor | Claude | Codex | |
| レビュー | review | Claude+Codex | Claude | competitive |
| **pre-commit-gate.sh** | **(決定論的)** | **script** | **-** | REVIEW完了・Codex review記録・retrospective状態を検証 |
| コミット | commit | Claude | - | |

## Support Skills

| Category | Skill | Purpose |
|----------|-------|---------|
| Orchestration | orchestrate | TDDサイクル全体の自律管理 |
| Diagnostic | diagnose | 複雑なバグの並列仮説調査 |
| Setup | onboard | プロジェクトTDD初期化 |
| Setup | skill-maker | スキル作成支援 |
| Setup | sync-skills | Codex用symlinkセットアップ |
| Security | security-scan | 脆弱性検出 |
| Security | security-audit | スキャン+レポート一括 |
| Security | attack-report | レポート生成 |
| Security | context-review | 誤検知確認 |
| Security | generate-e2e | E2Eテスト自動生成 |
| Meta | learn | セッションパターン抽出 |
| Meta | evolve | instinctからスキル自動進化 |
| Language | *-quality | 言語別品質チェック (auto) |
