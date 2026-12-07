---
paths:
  - "docs/cycles/**"
---
# Integration Verification — real-path invocation で config gap を検出する

unit test は mock/direct call を使うと「宣言された config/option が production path で呼ばれていない」gap を見逃す (can miss when tests bypass runtime wiring)。Cycle の Verification Gate に real-path invocation を 1 件以上含めることで latent wire-gap を phase 内で検出する。

## 適用範囲

non-trivial cycle で strong recommended (advisory spirit 維持、non-blocking)。Verification section 不在 or real-path invocation なしの場合は orchestrate が WARN ログを出力するが、cycle は block しない。

### 新 rule cycle への self-apply

新 rule を定義する cycle は、同 rule で定義した real-path invocation pattern を
**cycle 自身の `## Verification` section にも適用** する (dogfood 必須)。rule file /
template / skill docs だけでなく、自 cycle の Verification 実行でも self-apply を
証明する。plan phase で「本 cycle の Verification section に自作 rule を適用できるか」
を事前チェックする checklist が必要 (cycle 20260424_0900 #1)。

- 新 rule を定義する cycle は REVIEW 前に全成果物（テスト・スクリプト・doc）へ新 rule を checklist 適用する (cycle 20260703_1215 #1)

## 禁止事項

- Verification section に `bash tests/test-*.sh` + `grep`/`diff` のみしか書かない (real-invocation ゼロ = structural test のみ)
- mock/stub で assertion するだけ
- echo / printf で動作を偽装

## 推奨 (project type 別)

- **CLI**: `python -m app --config path && grep <expected> /tmp/stdout`
- **Web**: `docker compose up -d && curl -fsS localhost:PORT/health && docker compose down`
- **Config 変更時** (motivating bug): `python -m myapp --config new.yaml && grep "loaded_from: new.yaml" /tmp/myapp.log`
- **Library**: `python -c "from mymod import run; run('config.yaml')"`
- **dev-crew 内 (bash/doc project)**: gate/consumer/validator を real path で実行 — 例 `bash scripts/gates/pre-commit-gate.sh $cycle_doc`（$1 に cycle doc パスを渡すと当該 doc を直接検査。明示指定・推奨。project root を渡すと updated 最新の non-DONE を自動選択）or `bash scripts/validate-yaml-frontmatter.sh`。grep/diff のみは structural test として扱う
- **共通 (全 project type)**: Verification に書く script 呼び出しは「usage を実測」（ヘッダコメント / --help / 実行）で確認してから記載する。引数契約を名前から推測しない (cycle 20260702_1200 #3)
- **gate 強化 cycle**: 「gate ロジックの強化」と「全 caller が強化 gate を呼ぶ（全 caller pin）」を分離して両方 pin する。前者だけでは dead な防御になる。全モード契約テスト pin を『順序』だけでなく『gate 呼び出しの存在』にも適用する（real-path invocation の gate 版） (docs/cycles/20260717_1126_approval-reorder.md #2)
- **削除 cycle**: 「X は誰からも呼ばれていないから削除する」と言う cycle は、代替物にも同じ問いを返す。Verification に「代替物の caller を実測で示す」項目を置く（削除した staleness hook の代替の契約テストも、どこからも呼ばれていなかった） (20260906_1120 #3)
- **判定・検証系 script の導入 cycle**: Verification に「本 cycle の該当フェーズ自身で新機構を実走する」を含める。合成 fixture では出ない実データ形状（legacy キー混入、reviewer 出力の揺れ）を導入 cycle 内で踏める。自由に書かれてきた既存の文書（plan、Cycle doc）を読む gate は、Verification を待たず RED の前に、試作の読み方か grep を実物の集まり（docs/cycles、plan のフォルダ）に当て、BLOCK になる割合と書き方の揺れを数えて、揺れを Test List に入れる。実データの記録を読む処理に REVIEW の直しを入れたら、合成の再現で閉じず、実データへ流して直す前の出力と行単位で diff を取ってから REVIEW を閉じる。差が出た行は、直しの狙いどおりか退行かを原文で 1 件ずつ確かめる (20260903_1130 #4、20261119_1323 #1、20261204_1434 #1。Verification での実走では揺れが REVIEW まで見つからず、合成の再現だけで閉じた REVIEW の直しは実データで退行した)

## Evidence 記録

`## Verification` section に bash code block で記述。orchestrate Block 2c.5 が自動実行し stdout/stderr を `/tmp/dev-crew-verify-{cycle-id}/` に保存。exit code は `|| true` で吸収 (advisory 維持)。

## 出典

- YAML config wire-gap bug (プロジェクト D、2026-04-24 発見)
- `docs/cycles/20260424_0900_integration-verification-rule.md` — integration verification rule codify cycle
- `docs/cycles/20260423_1045_discovered-cycle2-followup.md` Insight 1 (REFACTOR full-suite baseline 必須) の対称ルール
- cycle 20260702_1200 #3
- cycle 20260703_1215 #1 — 新 rule cycle の全成果物 checklist 適用（self-apply 拡張）
- `docs/cycles/20260717_1126_approval-reorder.md #2` — gate 強化は全 caller pin で成立（dead 防御回避）
