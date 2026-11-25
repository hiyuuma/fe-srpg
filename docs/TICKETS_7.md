# TICKETS_7 — Phase 7（v1.1 品質向上パス）

対象: 『蒼天と灰の士官学校 — オルテア戦記』。共通ルール: 作業の節目ごとに git commit する（自分の変更ファイルだけを add する）。テストは `./game/run_tests.sh` 全件 PASS を維持。ヘッドレス起動でスクリプトエラー0件を確認してから完了とする。

## 7A 操作系（担当: Devin / SWE-2 medium）

現状はキーボード中心。マウスとタッチで全フローが完結するようにする。

- マウス: マップ画面でタイルのホバーハイライト、ユニットにホバーで移動範囲プレビュー、左クリックで選択→移動先指定→行動メニュー→攻撃対象指定まで既存キーボードフローと等価に完結、右クリックでキャンセル／1つ戻る
- カメラ: マウスホイールまたはドラッグでマップスクロール（既存カメラ実装があればそれに接続）
- タッチ: タップ＝クリックとして全操作可能に（project.godot の emulate mouse from touch を確認・有効化）。ボタン類の最小タップ領域を確保（テーマの最小サイズで対応できる範囲）
- 会話画面・拠点画面: クリック／タップで送る・選択できることを確認し、欠けていれば追加
- 既存のキーボード操作は壊さない。入力マッピングの追加分はテストを書く
- 主な対象: game/scenes/screens/map_screen.gd, map_board.gd, dialogue_screen.gd, base_camp_screen.gd, game/src/ui/game_flow.gd, game/project.godot

## 7B UI演出（担当: Cursor / Composer 2.5）※7A 完了後に着手

- フォント: Noto Sans JP（OFL）を game/assets/fonts/ に同梱し、テーマ既定フォントに設定
- タイトル画面: キーアート（res://assets/title-key-art.png（生成済み、game/assets/ にシンボリックリンク済み））を背景に敷き、タイトルロゴとメニューを現代的な配置に
- 会話演出: タイプライター文字送り（速度は既存設定と連動）、バックログ表示、オート再生、既読スキップ、名前プレートの質感向上
- 章タイトルカード: 各章 intro の前に章番号＋章題を大きく出す演出（フェードイン／アウト付き）
- 画面遷移: 主要遷移に黒フェードを統一適用
- プロローグ配線: 「はじめから」で game/data/dialogue/prologue.json を再生してから第1章へ進むよう game_flow に接続
- 音声配線: game/assets/audio/bgm/ のBGMを場面別（タイトル／戦闘／ボス／会話／拠点・野営地）に再生、game/assets/audio/se/ のSEを操作・戦闘に接続。音量設定は既存設定画面と連動
- 戦闘予測ウィンドウとHPバーの視認性・質感の改善

## 7C ストーリー強化（担当: Gemini CLI / Gemini 4 Neon）

- 既存形式の確認: docs/SCENARIO_DRAFT.md と game/data/dialogue/ の既存JSON（特に第1章 intro）を読み、会話JSONのスキーマ・話者ID・地の文（ナレーション）の表記法を完全踏襲する
- プロローグ執筆: 大陸オルテアと五勢力、五国条約と五国合同士官学校が設立された経緯、主人公レンが特待生として入学するまでを、地の文中心＋短い会話で描き、第1章 intro へ自然に接続する。分量は既存章 intro の1.5〜2倍程度
- 成果物: game/data/dialogue/prologue.json（ゲーム用）＋ docs/scenario/prologue.md（読み物版）
- yomiyasu スキルが利用可能なら推敲パスを通す。不可なら丁寧な自己推敲を1回行う
- 既存ファイルは変更しない（新規2ファイルのみ）

## 7D サウンド（BGM: Suno Pro / SE: 合成）

- BGM 5曲（全てインストゥルメンタル、ループ再生に耐える構成）: タイトル（壮大で希望のあるオーケストラ）、戦闘（緊張感のあるオーケストラ）、ボス（重厚で暗い）、会話（静かなピアノと弦）、拠点・野営地（温かいアコースティック）
- 配置: game/assets/audio/bgm/bgm_title.mp3, bgm_battle.mp3, bgm_boss.mp3, bgm_calm.mp3, bgm_camp.mp3
- SE: 決定／キャンセル／カーソル移動／攻撃ヒット／撃破／レベルアップ等の基本セットを合成音で用意し game/assets/audio/se/ へ（配線は7B）
