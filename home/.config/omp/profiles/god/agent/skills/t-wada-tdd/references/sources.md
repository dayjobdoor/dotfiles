# 出典

2026-12-04 に到達を確認した資料。スキルの規則と食い違ったら出典を読み直し、食い違いを報告する。

| ID | 出典 | 何を裏付けるか |
| --- | --- | --- |
| CANON-TDD | Kent Beck, "Canon TDD", 2023. https://tidyfirst.substack.com/p/canon-tdd ／ 和田卓人 訳「【翻訳】テスト駆動開発の定義」, 2024. https://t-wada.hatenablog.jp/entry/canon-tdd-by-kent-beck | 手順は テストリスト → 1 件だけテストにする → 通す → 必要ならリファクタ → 繰り返す。誤りの例: 実行した値を期待値に写す、Green の途中でリファクタを混ぜる、リストを先に全部テストにする、早すぎる抽象化。開発者テストとテストファーストは TDD の必要条件で、十分条件ではない |
| TDDBE | Kent Beck 著、和田卓人 訳『テスト駆動開発』オーム社, 2017, ISBN 978-4-274-21788-3. https://www.ohmsha.co.jp/book/9784274217883/ | 仮実装、明白な実装、三角測量（目次で確認。本文の正確な規則は未確認）。付録 C「訳者解説：テスト駆動開発の現在」 |
| TWADA-OVERVIEW | 和田卓人「自動テストとテスト駆動開発、その全体像」gihyo.jp, 2024（初出 Software Design 2022 年 3 月号）. https://gihyo.jp/article/2024/01/automated-test-and-tdd | 自動テストは品質保証としては物足りず、第三者の目が要る。テストを先に書きすぎると範囲が膨らむ。レガシーコードのジレンマ。各ステップは単一の目的 |
| CHARACTERIZATION | Michael Feathers, "Characterization Testing", 2016. https://michaelfeathers.silvrback.com/characterization-testing ／ 同 *Working Effectively with Legacy Code*, 2004 | わざと誤った期待値で実行し、失敗メッセージの実際の値を写す。テスト名は分かった振る舞いに改める。バグと確定するまではテストを残す。利用者がその振る舞いに依存していることがある |
| TDD-DISSECTION | Fucci, Erdogmus, Turhan, Oivo, Juristo, "A Dissection of the Test-Driven Development Process: Does It Really Matter to Test-First or to Test-Last?", IEEE TSE, 2017. https://arxiv.org/abs/1611.05994 | 品質と生産性の向上は、刻みの細かさと一様さに関連した。テストを先に書くか後に書くかの順序は、重要な影響を持たなかった |
| WHEN-TO-MOCK | Vladimir Khorikov, "When to Mock", 2020. https://enterprisecraftsmanship.com/posts/when-to-mock/ | プロセス外の依存を、自分で管理するもの（自前の DB）と管理しないものに分け、モックは後者だけ |
| SWE-BOOK | Winters, Manshreck, Wright 編, *Software Engineering at Google*, 2020, 12・13 章. https://abseil.io/resources/swe-book/html/ch12.html | リファクタリングでテストは変わらない。バグ修正は欠けていたテストケースを足す。隔離より現実性を優先する |

## 出典の無い規則（慣習）

- 最初から通ったテストを、書いた意図で分類する表（CANON-TDD が述べるのは「失敗を確認する」ことまで）。
- レビューの状況の扱い。TDD は進め方なので、出典は成果物のレビューを直接扱っていない。
- 状況を依頼の言葉とコードの状態で分けること。

## 未確認

和田卓人『質とスピード』（スライド本文を取得できず）、Karac と Turhan "What Do We (Really) Know about Test-Driven Development?"（IEEE Software 2018、書誌のみ）。
