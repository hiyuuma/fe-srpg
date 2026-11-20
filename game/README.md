# ShikanSRPG — Phase 2 engine + Phase 3 UI (Godot 4.7.2 / GDScript)

FE風オリジナルSRPG『士官学校と五年後の戦争』。
ロジックは `src/core/` の `RefCounted` クラス（F01〜F08）、画面は `scenes/` と `src/ui/` が担当する。

## 初回セットアップ（立ち絵リンク）

```sh
cd game
chmod +x scripts/link_assets.sh
./scripts/link_assets.sh
```

`assets/portraits/` と `assets/art-gate/` にリポジトリ直下の PNG へシンボリックリンクが張られる。

## 構成

```
game/
  project.godot
  scenes/
    main.tscn              メインシーン（1920×1080・リサイズ追従）
    main.gd                画面フェーズ切替
    screens/               U01〜U07 各画面スクリプト
  src/
    core/                  Phase 2 ロジック（原則変更しない）
    ui/                    フロー・マップ描画補助・戦闘解決 UI
  data/
    balance.json
    characters.json
    dialogue/              序章会話 JSON
    maps/prologue_training.json
  scripts/link_assets.sh
  tests/
  run_tests.sh
```

## 画面遷移（U01）

`GameFlow` オートロードが章フローを管理する。

| フェーズ | 内容 |
|---------|------|
| TITLE | 仮ロゴ・新規開始 |
| DIALOGUE | 序章 `prologue_intro.json`（U05） |
| PREP | 出撃準備スタブ |
| MAP | 北演習場・味方4／敵3（U02〜U03, U04, U07） |
| BASE | 拠点 AP（U06） |
| NEXT_STUB | 次章スタブ → タイトルへ |

遷移 API（`GameFlow`）:

- `begin_new_game()` — タイトルから序章開始
- `on_dialogue_finished()` / `on_prep_finished()` / `on_map_victory()` / `on_base_finished()` / `on_next_stub_continue()`
- `store_turn_snapshot(units)` / `rewind_turn()` — 巻き戻し（U07）
- `set_loss_mode("classic"|"casual")` — ロストモード

## テスト実行

```sh
./run_tests.sh
```

終了コード 0=全件PASS。Phase 2 の 157 アサーションは UI 追加後も PASS 必須。

## メインシーン起動確認（ヘッドレス）

ゲーム本編シーンをエラーなくロードできることを確認する:

```sh
GODOT=~/.local/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64

# 1) ユニットテスト（従来どおり）
"$GODOT" --headless --path . -s tests/run_tests.gd; echo "tests exit: $?"

# 2) メインシーンのロード（約 2 秒で終了）
"$GODOT" --headless --path . --quit-after 120
echo "main boot exit: $?"
```

`--quit-after 120` でメインシーン（`scenes/main.tscn`）を初期化し、stderr にスクリプトエラーが無いことを目視確認する。
GUI ありの操作確認は同バイナリで `project.godot` を開き、F5 実行。

## Windows ビルド（S05）

`export_presets.cfg` に "Windows Desktop" プリセットを定義済み（x86_64・release・
`tests/` 除外・pck 分離）。エクスポートテンプレート 4.7.2.stable が必要。

```sh
GODOT=~/.local/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64
cd game
mkdir -p build/windows
"$GODOT" --headless --path . --export-release "Windows Desktop" build/windows/ShikanSRPG.exe
```

成果物：`build/windows/ShikanSRPG.exe` と `build/windows/ShikanSRPG.pck`
（`build/` は git 管理外）。

## スライス実装メモ（Phase 4 / S03-S04）

- 章進行は `GameFlow.SLICE_SCRIPT` が駆動する。会話 ID・マップ ID・拠点 AP 種別は
  `GameFlow.current_*` 経由で各画面に渡る。
- 章区切りで `user://slice_save.json` にセーブ（タイトルの「つづきから」で再開）。
- `data/maps/ch8_model.json` の `init_supports` が `nicholas|ren` / `dirk|nicholas`
  を B 相当（60pt）で初期化する。スライスで説得分岐を踏みやすくするための
  データ側の仕掛け（実際の支援値ではなくデモ用プリセット）。
- 説得デモ：`persuade` ブロック — レン or ディルクがニクラスに隣接し「会話」を
  選ぶと `ch8_boss_nicholas` 再生後に F05 条件（支援B以上 ＋ 目付将校撃破
  `watcher_down` フラグ）を評価。成功でニクラス撤退・勝利条件が残敵掃討へ変更。

## 設計メモ（Phase 2）

- 武器相性・支援・拠点 AP・セーブ形式は `data/balance.json` を参照。
- `balance.json` の `meta.rewind_per_chapter` が章ごとの巻き戻し回数（U07）。
- マップ上ユニットは兵種色チップ＋頭文字プレースホルダ。立ち絵は会話・ステータス・拠点会話で使用。
## 5A メモ（A01〜A03・仮置き判断）

- `data/dialogue/ch3_*`, `ch4_*`, `ch5_*`, `ch6_*`, `interlude_intro.json` はダミー。
  別レーン（Neon）が同名ファイルで納品するので、差し替えだけで本文化する。
- `data/characters.json` の `smg_*`/`clan_*`/`gotz`/`rad_*`/`volk`/`inspector`/
  `shade_*`/`broker`/`captain`/`ff_*`/`seal_bearer`/`mask_officer`/`delegates` は
  第3〜6章用の新規敵・NPC。数値は `wolf_*`（ch2）→ `imp_*`（ch8）の間を
  章ごとに段階的に埋めた仮バランス。ボス固有名（ゴッツ／ボルク／闇ブローカー／
  仮面の指揮官）も仮置き。
- マップ JSON `events` ブロックと `MapRules.apply_events()` は A03 で追加した
  汎用イベントトリガー（turn / flags / unit_dead、any でOR可）。第6章の
  真相開示（truth_signal フラグ or 4ターン目）→ 増援＋勝利条件が
  survive→defeat_all に変化する実装に使用。
- ch6 の防衛ターン数（6）・増援数（5）は仮置き。
