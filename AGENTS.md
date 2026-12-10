# dev-crew

AI development team as a single Claude Code plugin.

## Start Here

1. Read [CONSTITUTION.md](CONSTITUTION.md) for principles and [docs/workflow.md](docs/workflow.md) for development flow
2. Check [docs/STATUS.md](docs/STATUS.md) and `docs/cycles/` for active work
3. If an `IN_PROGRESS` cycle exists, continue it; otherwise start with `spec`

## Tech Stack

- **Target Languages**: PHP, Python, TypeScript, JavaScript, Flutter, Hugo
- **Security**: OWASP Top 10, CWE Top 25

## Skills

Skills available: spec, red, green, refactor, review, commit, orchestrate, diagnose, onboard, sync-skills, skill-maker, cycle-retrospective, codify-insight, learn, evolve, security-scan, attack-report, context-review, generate-e2e, security-audit, php-quality, python-quality, ts-quality, js-quality, flask-quality, flutter-quality, hugo-quality, careful

## Quick Start

```bash
# Run all structure validation tests
bash run-tests.sh

# Run a specific test
bash run-tests.sh tests/test-plugin-structure.sh
```

## TDD Workflow

```
spec → plan-review → approve → /orchestrate (Cycle doc → pre-red-gate → RED → GREEN → REFACTOR → REVIEW → cycle-retrospective → pre-commit-gate → COMMIT)
```

Cycle docs: `docs/cycles/YYYYMMDD_HHMM_<topic>.md`

### Post-Approve Action

plan review（Claude 設計レビュー + Codex利用可能時は competitive review）は承認前の spec 内（Step 8）で完了済み。Plan mode を抜けたら `/orchestrate` を起動する（プロンプトベースの規律。hook による強制ブロックではない）。orchestrate の中では、PdM が Cycle doc・テスト・実装を直接書いてよい（委譲は任意）。レビューは実装と別の文脈の敵対的レビューに任せる。

## Quality Standards

| Metric | Target |
|--------|--------|
| Test coverage | 90%+ (min 80%) |
| Static analysis | 0 errors |
| Test design | Given/When/Then |
| SKILL.md | < 100 lines |

## Key Constraints

| Constraint | Rule |
|-----------|------|
| SKILL.md | < 100 lines. Detail goes in reference.md (Progressive Disclosure) |
| Agents | Markdown with YAML frontmatter (name, description, model, tools?). read-only agent は tools で Read/Grep/Glob に限定、writer は tools 省略で全継承。例外: dast-crawler は Playwright MCP のツール名制約（未設定環境で起動拒否）のため tools 省略で全継承（writer ではない）。`memory` を持つ agent は必ず `disallowedTools: Write, Edit` を併記する（memory 併用時は tools 宣言外の Write が有効化されるため）。例外: adversarial-reviewer は不具合の再現のため Bash を持つ。Write/Edit は disallowedTools で外すが、Bash 経由の書き込みは防げないので、orchestrate が `scripts/gates/worktree-fingerprint.sh` の前後比較で作業ツリーの不変を確かめる |
| Cycle docs | `docs/cycles/YYYYMMDD_HHMM_description.md` |
| Git | `<type>: <subject>` (feat/fix/docs/refactor/test/chore) |
| Tests | All changes require passing tests before commit |

## Structure

```
dev-crew/
├── agents/          # Agent definitions (flat), security agents included
├── skills/          # Skills (each: SKILL.md + reference.md)
├── scripts/gates/   # Deterministic gate scripts (pre-red, pre-commit)
├── rules/           # Rules by load trigger: always / cycle-scoped / file-scoped
├── tests/           # Shell test scripts
└── docs/            # See docs/README.md
    └── decisions/   # Architecture decisions (ADR)
```

## References

| Topic | Location |
|-------|----------|
| Constitution (principles) | [CONSTITUTION.md](CONSTITUTION.md) |
| Workflow (dev flow) | [docs/workflow.md](docs/workflow.md) |
| Roadmap | [ROADMAP.md](ROADMAP.md) |
| Architecture | [docs/architecture.md](docs/architecture.md) |
| Skills | Plugin system auto-discovery (SKILL.md description) |
| Terminology | [docs/terminology.md](docs/terminology.md) |
| Status | [docs/STATUS.md](docs/STATUS.md) |
