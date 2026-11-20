# 5A 会話文発注書：学園編 第3〜6章（Neon 用）

担当：Antigravity（agy）／Gemini 4 Neon High ／ 検収：Muse
正典：docs/SCENARIO_DRAFT.md（確定版）の §4（章詳細）・§5（口調定義）・§7.4（文量目安）。
形式：F06 の会話 JSON 形式（game/data/dialogue/ の既存ファイルが実サンプル）。話者IDは game/data/characters.json のキーと完全一致。レンの一人称は「俺」。

## 成果物（game/data/dialogue/ に JSON、docs/scenario/ に読み物版 .md）
1. `ch3_intro.json` / `ch3_outro.json` — 第3章（原案 §4 の章詳細に沿う）
2. `ch4_intro.json` / `ch4_outro.json` — 第4章
3. `ch5_intro.json` / `ch5_outro.json` — 第5章（戦争の足音が近づく転調）
4. `ch6_intro.json` / `ch6_outro.json` — 第6章（先帝暗殺の報せ、偽旗作戦の真相開示、学園解散、「五年後の春、白橋で」の約束）
5. `interlude_intro.json` — 幕間（解散から五年後への導入。短めでよい）

## ルール
- 第2章で置いた伏線（刻印なき軍用武具）を第6章で必ず回収する。伏線の置き直しや矛盾する真相は禁止。
- 文量は §7.4 の目安内。トーン配分（日常／笑い／衝突）を章ごとに意識する。
- ロタールが台詞を持つ場合は §5 の口調定義に従う（宿敵としての格を保つ）。
- 既存作品の固有名詞・台詞の引用は禁止。
- 書き上げ後に yomiyasu の観点で自己推敲し、読み物版の末尾に推敲メモを残す。
- ファイルごとにコミットすること。
