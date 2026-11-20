# ShikanSRPG — Phase 2 engine (Godot 4.7.2 / GDScript)

FE風オリジナルSRPG『士官学校と五年後の戦争』のエンジン層。
ロジックはすべてシーン非依存の `RefCounted` クラス（`src/core/`）にあり、
数値は `data/balance.json`／`data/characters.json` に集約している。

## 構成

```
game/
  project.godot
  data/
    balance.json            地形・武器・相性・成長・支援・拠点・CC等の全数値
    characters.json         原案12名の基礎ステータス/成長率/学園・戦争兵種
    dialogue/               会話スクリプトJSON（序章サンプル同梱）
  src/core/
    data_db.gd      DataDB       JSONローダ（全ロジックの数値窓口）
    unit.gd         Unit         ユニット実行時状態（保存/復元対応）
    map_grid.gd     MapGrid      F01 グリッド・地形効果・ダイクストラ移動範囲/経路
    combat.gd       Combat       F02 相性・命中/回避/必殺・ダメージ・追撃・予測
    enemy_ai.gd     EnemyAI      F03 敵AI（射程内最適攻撃/接近/ボス待機）
    growth.gd       Growth       F04 EXP・レベルアップ（乱数/固定）・兵種分岐
    support.gd      SupportSystem F05 支援値蓄積・C/B/Aランク・説得条件
    dialogue.gd     DialoguePlayer F06 会話再生（送り/スキップ/オート/バックログ）
    base_camp.gd    BaseCamp     F07 拠点AP制（会話/訓練/整備/完全スキップ）
    save_system.gd  SaveSystem   F08 JSONセーブ/ロード・タイムスキップ変換
  tests/
    run_tests.gd    ランナー（tests/test_f*.gd を順に実行）
    test_base.gd    assert ハーネス
    test_f01..f08   チケット別テスト
  run_tests.sh
```

## テスト実行

```sh
./run_tests.sh
# または直接:
~/.local/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64 \
  --headless --path . -s tests/run_tests.gd
```

終了コード 0=全件PASS。出力の最終行に `N suites, M assertions: X passed, Y failed`。

注意：新規 `class_name` を追加した場合、エディタのグローバルクラス
キャッシュが無い環境ではテスト側は `preload` で読む形にしてある
（テスト/相互依存は preload 前提なのでエディタ起動不要）。

## 設計メモ

- 武器相性：物理(剣>斧>槍>剣)・魔法(理>光>闇>理)、命中±15・威力±1。
- 支援Aは `war_phase` フラグ時のみ開放（`SupportSystem.rank`）。
- 説得条件は `SupportSystem.can_persuade(cond, ctx)` に
  ランク・対象ペア・章フラグ・生存条件を辞書で渡す形式。
- タイムスキップ：学園編レベル+5（上限20）で war_class に変換、
  支援・生死・フラグはそのまま引き継ぎ（`SaveSystem.timeskip`）。
