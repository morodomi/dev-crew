---
feature: p3-codify-destination-order
cycle: 20261208_1643
phase: DONE
complexity: trivial
test_count: 3
risk_level: low
retro_status: captured
plan_file: /Users/morodomi/.claude/plans/sparkling-dreaming-bengio.md
created: 2026-12-08 16:43
updated: 2026-12-08 17:06
---

# P3: codify の落とし先を「検査 → lint → テスト → 文書」の順にする

NEXT.md の P3（繰り返す指摘を発生源で止める）。軽い流れ（P2 の決定。文書とテストだけの変更）で流した。

## 発生源

codify-insight の振り分けが、再発した insight を rules（文書）へ送る作りだった。

- SKILL.md: 「同 key phrase が 2+ 回再発 → 自動 `codified` → `rule`」
- reference.md の頻度閾値の表: 「2+ (codified 実績なし) → `codified` → `rule` (promotion)」

文書は再発を止めていなかった。2026-12-03 の codify では、rules に入れた 5 件のうち 3 件が既存の条項があるのに再発したもので、2026-12-07 にも 2 件（20261204_1638 #1・#2）あった。

## 変えたこと

- skills/codify-insight/SKILL.md: 2+ 回再発の行を「落とし先の順で判定。rule は ① 〜 ③ で止められないときだけ」にした。優先ルールの先頭 2 行を、落とし先の順と「既存の条項があるのに再発したものには文面を足さない」の 2 行に置き換えた（99 行のまま）
- skills/codify-insight/reference.md: 頻度閾値の表の 2 行を落とし先の順の参照に替えた。`## 落とし先の順` 節を足した（4 段の表、上から当てる、① 〜 ③ は実行中に作らず deferred、作るのは機械が止めなかった失敗だけ、既存の条項があるのに再発したものの 3 分岐、例）。TDD Timing Heuristics の rule の行を、① 〜 ③ を先に当てる形にした
- tests/test-codify-insight.sh: TC-29a〜c を足した

## 新しい検査を作らなかった理由

材料にした 5 件は、どれも新しい検査を作る根拠（機械が止めずに実害が出た）が無かった。

| insight | 内容 | 見たこと |
|---|---|---|
| 20261204_1638 #1 | 逆向き契約の grep | tests/test-local-rules-separation.sh が `plan-discipline.md` の名前を持つので、ファイル名で探す検査なら拾える。ただ full suite が 1 回目で落とし、手戻りは再実行 1 回だった |
| 20261204_1638 #2 | 実際の形で探す | 敵対的レビューが COMMIT の前に止めた。何を探すかは issue ごとに違う |
| 20261112_1138 #1 | 独立した検証 | gate ごとに中身が違い、汎用の検査にできない |
| 20261119_1323 #1 | 実データの揺れ | 同上 |
| 20261119_1323 #3 | ロケール | 20261118_2304 #2 の負例を rules/shell-scripts.md に入れた後は再発していない |

20261204_1638 #1・#2 は、新しい規則では「機械がこの cycle で止めていた」で no-codify になる。2026-12-07 の Codify Decisions（deferred）は APPEND-ONLY なので書き換えない。

#247（onboard が手順を書き写す）は P3 の「発生源で止める」に当たるが、onboard のテンプレート全体の作り直しになり、P5 の後に流れ全体を考え直す予定なので、そこで判断する。

## 受け入れ条件の結果

- AC-1: PASS（TC-29a・TC-29b）
- AC-2: PASS（TC-29c）
- AC-3: PASS（full suite 125 / 0。TC-21・22・26・28 は変えずに通る。SKILL.md は 99 行）
- AC-4: この doc（validate-cycle-frontmatter.sh）と CHANGELOG の `[Unreleased]`（PR #314 の rules 3 条と今回の変更）

## 変異（repo を scratchpad に写し、写しに 1 つずつ入れて test-codify-insight.sh を流した）

| 変異 | 結果 |
|---|---|
| SKILL.md の 2+ 回再発の行を「自動 `codified` → `rule`」に戻す | TC-29a で検出 |
| SKILL.md の「② lint」を消す | TC-29a で検出 |
| reference.md の表に promotion の行を戻す | TC-29b で検出 |
| reference.md の表から「落とし先の順」の参照を消す | TC-29b で検出 |
| 「機械が止めていた → no-codify」の分岐を消す | TC-29c で検出 |
| 「文面を足さない」を消す | TC-29c で検出 |
| 統合の分岐を消す | TC-29c で検出 |
| （REVIEW の後）2+ 回再発の行を「質問せず `rule` に昇格する」に言い換える | TC-29a で検出 |
| （REVIEW の後）表の 2+ (条項なし) の行を「自動で `rule` に振り分ける」に言い換える | TC-29b で検出 |
| （REVIEW の後）deferred の分岐を消す | TC-29c で検出 |
| （REVIEW の後）no-codify の分岐の条件を「止めていなかった」に反転する | TC-29c で検出 |
| （REVIEW の後）SKILL.md の「機械が止めていたもの → no-codify」を消す | TC-29a で検出 |

TC-29c の最初の形（「機械」と「止めていた」が同じ行）は、節の冒頭の理由の文（「機械（テストと承認前のレビュー）が止めていた」）で満たせてしまい、分岐を消しても通った。分岐の行（`→ \`no-codify\`` と同じ行）で見る形に直してから変異を流した。

## Progress Log

### 2026-12-08 16:43 - RED
- TC-29a〜c を足し、修正前の文書で 3 本とも FAIL を確認（PASS 34 / FAIL 3）
- Phase completed

### 2026-12-08 16:43 - GREEN
- SKILL.md と reference.md を直し、test-codify-insight.sh が PASS 37 / FAIL 0。SKILL.md は 99 行
- Phase completed

### 2026-12-08 16:55 - REFACTOR
- 軽い流れのため refactor skill は使っていない。full suite 125 / 0
- Phase completed

### 2026-12-08 16:55 - REVIEW
- Codex の敵対的レビュー 1 回（新しいセッション 01a2549e-de51-7bc3-8e14-9d0b7279affa、read-only）。作業ツリーの指紋は前後で一致
- Codex review: 直す 4 / 人間に戻す 0 / 記録のみ 0
- 直す 1（P2、文書の矛盾）: 条項の無い insight で、この cycle に機械が止めていたものを、SKILL.md は ③ で止められるとして deferred、reference.md は no-codify と読める。SKILL.md の落とし先の行に「この cycle で機械が止めていたもの → no-codify」を足した（99 行のまま）
- 直す 2（P2、TC-29a・b の見逃し）: 言い換え（「質問せず rule に昇格する」「自動で rule に振り分ける」）で自動昇格を戻しても通った。禁止の文字列でなく、2+ 回再発の行と表の 2+ の行のすべてが「落とし先の順」を持つことを見る形にした。TC-29a に「機械 ... → no-codify」の行も足した
- 直す 3（P2、TC-29c の見逃し）: deferred の分岐を消しても、no-codify の分岐の条件を「止めていなかった」に反転しても通った。番号付きの分岐の行だけを取り出し、条件と判定値を同じ行で見る形にした
- 直す 4（P3、要件の外の長大入力）: `grep ... | grep -q` が pipefail 下で前段の SIGPIPE により失敗になる。後段を `>/dev/null` にした（rules/shell-scripts.md の既知の型）
- 直した後: Codex が示した 4 つの変異と SKILL.md の新しい行を消す変異を加えた 12 種がすべて検出。修正前の文書（HEAD）では TC-29 の 3 本がそろって FAIL。full suite 125 / 0
- Phase completed

### 2026-12-08 17:06 - COMMIT
- COMMIT 前の md を人間が確認し、コミット・PR・マージを承認
- Phase completed

## Retrospective

### Insight 1

- **Failure**: TC-29 を「禁止の文字列が無い」（`自動 \`codified\` → \`rule\``、`(promotion)`）と「語が区間のどこかにある」で書いた。自分で作った変異 7 種は全部検出したが、変異も同じ文字列から作っていたので、言い換えで自動昇格を戻す変異、分岐を 1 つ消す変異、条件を反転する変異を見逃した。敵対的レビューが 4 種を再現した
- **Final fix**: 新しい振る舞いがある行（2+ 回再発の行、表の 2+ の行、番号付きの分岐の行）を取り出し、条件と判定値を同じ行で見る形にした。言い換え・削除・反転の変異を足して 12 種を検出
- **Insight**: 「X をしない」契約は、禁止の文字列の不在でなく、その場所が新しい振る舞い（参照先・判定値）を持つことで固定する。変異は自分の書いた文字列からでなく、言い換え・分岐の削除・条件の反転の 3 つの型から作る。rules/test-patterns.md の変異と文言 pin の条項（20260907_1324 #2 ほか）と同じ型の再発で、この cycle では敵対的レビューが止めた

### 想起漏れ

- **設問**: 今回の手戻りは、過去のどの cycle doc を最初に読んでいれば防げたか
- **回答**: docs/cycles/20261204_1718_p2-light-code.md（変異を外す TC の文字列から作り、要約から漏れた文字列を見逃した。同じ「変異の作り方が狭い」型）
