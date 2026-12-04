# dev-crew の全体図

最終更新: 2026-12-04

**この文書の役割**: dev-crew に何があって、どう繋がっているかを 1 枚で把握する。ブラウザで読む前提（`mdopen docs/OVERVIEW.md`）。

- 詳細な設計 → [architecture.md](architecture.md)
- 開発の手順 → [workflow.md](workflow.md)
- 原則と判断基準 → [../CONSTITUTION.md](../CONSTITUTION.md)
- **全体像 → この文書**

---

## 1 行で言うと

**人間が「やりたいこと」と「OK/NG」だけ出せば、設計からコミットまで AI が回す仕組み。**

## 流れ

```mermaid
flowchart TD
    H["人間: やりたいこと"] --> SPEC["spec<br/>計画を書く"]
    SPEC --> PR["plan review<br/>Codex が計画を批判"]
    PR --> OK{"人間: OK/NG"}
    OK -->|NG| SPEC
    OK -->|OK| ORCH["orchestrate<br/>以降を仕切る"]

    ORCH --> RED["RED<br/>失敗するテストを書く"]
    RED --> GREEN["GREEN<br/>通す実装を書く"]
    GREEN --> REF["REFACTOR<br/>整える"]
    REF --> REV["REVIEW<br/>別の文脈の敵対的レビュー 1 回<br/>（Codex、無ければ adversarial-reviewer）"]
    REV --> TRI["振り分け<br/>直す / 人間に戻す / 記録のみ<br/>修正役が直す。再レビューしない"]
    TRI --> RETRO["振り返り<br/>失敗を次に効く形で残す"]
    RETRO --> OK2{"人間: COMMIT 前の確認<br/>（人間に戻した指摘もここ）"}
    OK2 -->|OK| COMMIT["COMMIT"]

    GATE1["pre-red-gate"] -.止める.-> RED
    GATE2["pre-commit-gate"] -.止める.-> COMMIT

    style H fill:#e8f4ff,stroke:#4a90d9
    style OK fill:#e8f4ff,stroke:#4a90d9
    style OK2 fill:#e8f4ff,stroke:#4a90d9
    style GATE1 fill:#fff0f0,stroke:#d96a6a
    style GATE2 fill:#fff0f0,stroke:#d96a6a
```

青が**人間が判断する場所**、赤が**機械が強制的に止める場所**。それ以外は AI が回す。

## 部品

| 置き場 | 何か | 触るとき |
|---|---|---|
| `skills/` | AI への手順書。`/spec` `/orchestrate` などで呼ぶ | 手順を変えたいとき |
| `agents/` | 役割ごとの AI。実装者・レビュアー・攻撃役など | 誰にやらせるかを変えたいとき |
| `scripts/gates/` | **止める仕組み**。条件を満たさないと先へ進めない | 「AI が手順を飛ばす」を防ぎたいとき |
| `scripts/hooks/` | Claude Code に割り込む仕組み。危険コマンドの阻止など | 事故を機械的に防ぎたいとき |
| `rules/` | 過去の失敗から作った禁止事項・推奨事項 | 同じ失敗を繰り返したとき |
| `tests/` | 上記すべてが壊れていないことの検査 | 何か変えたら必ず |
| `run-tests.sh` | テストを走らせる入口 | テストを走らせるとき |
| `docs/cycles/` | 1 回の開発の記録（**AI 向けの詳細記録**） | 「なぜこうなったか」を掘るとき |

### なぜ gates と rules が分かれているか

`rules/` は**文章**なので、AI が読んでも守るとは限らない。実際に守らせたいことは `scripts/gates/` に**コード**として書く。CONSTITUTION 原則 6 の「LLM に手順を守れと指示するのではなく、ゲートが止める」がこれ。

**文章で 2 回防げなかったことは、コードに昇格させる**（2-strike rule）。

## テストの走らせ方

```bash
bash run-tests.sh                              # 全部
bash run-tests.sh tests/test-plugin-structure.sh  # 1 本だけ
```

走る前に、他のテストプロセスが既に走っていないかだけを見て、走っていれば止まる（多重起動の抑止）。実行はリポジトリのコピーの上で行うので、走っている最中にファイルを触っても結果は汚れない。強制終了などでコピーの残骸が残っていたら、削除はせず起動時に警告する。

終了コードの意味:

| コード | 意味 |
|---|---|
| 0 | 全部通った |
| 1 | 実行したテストのうち 1 件以上が落ちた |
| 2 | runner が開始できなかった（多重起動・コピー失敗など） |
| 3 | 引数がおかしい |

シグナルで止まった場合は別枠（TERM=143 / INT=130 / HUP=129）。

## 最近変えたところ

| いつ | どこ | 何を |
|---|---|---|
| 2026-09-13 | `run-tests.sh` | テスト実行前の負荷チェックと、コピー上での実行を追加。[cycle doc](cycles/20260913_0059_runner-admission-snapshot.md) |
| 2026-09-16 | `run-tests.sh` / テストの入れ子 | 前回追加した指紋の三点照合・再試行・PID/所有者追跡・reaper・load/memory 判定を削除し、入れ子実行（`test-doc-consistency.sh` TC-13 / `test-factory-model-adaptation.sh` TC-14 が全スイートを再実行していた構造）も除去。終了コードを 0/1/2/3 に縮小。[cycle doc](cycles/20260916_1634_shrink-runner-remove-nesting.md) |

前回（2026-09-13）は「遅さ」を測らずに整合機構を作ってしまい、`run-tests.sh` が肥大化した。今回はまず実測し（入れ子込みで延べ 458 回実行していたテストが、除去後は 117 回になる）、実測に基づいて削れるものだけを削った。
