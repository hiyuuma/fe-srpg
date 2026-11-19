# DeepSeek 経路メモ（Phase 0 スモークテスト、2026-11-20 実測）

設定矛盾チェック／相互レビュー用の OpenCode Go 経由 DeepSeek 呼び出し経路。

## 確認できたこと
- 認証：`~/.local/share/opencode/auth.json` の `opencode-go.key` を使用（値は記録しない）。
- モデル一覧：`GET https://opencode.ai/zen/go/v1/models` が 200 を返し、
  `deepseek-v4.1-flash`（実体は 1017 チェックポイント）と `deepseek-v4-pro` が存在する。
- Python urllib では 403 になったため、呼び出しは **curl** を使う（このVMのプロキシ経路との相性）。
- Chat Completions にはヘッダ **`x-opencode-session: <任意のセッションID>` が必須**
  （無いと MissingSessionID エラー）。

## 残るブロッカー（ユーザー操作が必要）
- 現状は HTTP 400：`This OpenCode Go model is hosted outside Europe and the United States.
  Select Global at https://opencode.ai/console/<org>/settings/privacy#regions to use it.`
- つまり OpenCode Console の Privacy 設定で地域を **Global** に変更しないと DeepSeek 系は使えない。
- これはアカウントのデータ取り扱い地域の変更なので、Muse は勝手に変更せずユーザーの操作を待つ。
- ユーザーが Global を選択した後に、同じスモークテスト（矛盾2件を仕込んだ設定資料の検出）を
  再実行して経路を確定する。
