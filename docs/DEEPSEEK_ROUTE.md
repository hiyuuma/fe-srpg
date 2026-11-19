# DeepSeek 経路メモ（Phase 0 スモークテスト、2026-11-20 実測）

設定矛盾チェック／相互レビュー用の OpenCode Go 経由 DeepSeek 呼び出し経路。

## 確認できたこと
- 認証：`~/.local/share/opencode/auth.json` の `opencode-go.key` を使用（値は記録しない）。
- モデル一覧：`GET https://opencode.ai/zen/go/v1/models` が 200 を返し、
  `deepseek-v4.1-flash`（実体は 1017 チェックポイント）と `deepseek-v4-pro` が存在する。
- Python urllib では 403 になったため、呼び出しは **curl** を使う（このVMのプロキシ経路との相性）。
- Chat Completions にはヘッダ **`x-opencode-session: <任意のセッションID>` が必須**
  （無いと MissingSessionID エラー）。

## 確定（2026-11-20、ユーザーが Global を設定後に再実行）
- 前提：OpenCode Console の Privacy 設定で地域を **Global** にする必要がある
  （DeepSeek系は欧米圏外ホスティングのため。未設定時は HTTP 400 でその旨が返る）。
  アカウントのデータ取り扱い地域の変更なので、変更はユーザーが実施した。
- スモークテスト合格：矛盾を2件仕込んだ設定資料（創立年数 120年 vs 80年記念祭／
  担任の性別・経歴の不一致）を **2件とも正確に検出**し、矛盾のない項目（主人公の属性）は
  矛盾なしと正しく判定した。
- 実用上の注意：V4.1 Flash は推論モデルで、推論トークンが出力枠を食う。
  `max_tokens` は 800 では最終回答が空になるため、レビュー用途では **4000以上** を確保する。
- コスト実測：1回あたり list cost 約 $0.0006、Go の allowance 消費 約 $0.00036 と無視できる水準。
