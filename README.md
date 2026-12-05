# kindle-dashboard

脱獄した Kindle（10世代・600x800）を、天気と時計を表示するダッシュボードにするプロジェクトです。

<img src="docs/images/kindle_dashboard.png" width="360" alt="Kindle 実機に表示したダッシュボード（東京駅の天気のサンプル）">

*Kindle 実機の画面をそのままキャプチャしたものです（地点は例として東京駅にしています）。*

- 天気の画像は GitHub Actions が30分ごとに作り、GitHub Pages で公開します。サーバーは要りません
- Kindle は画像を取りに行って全面に描き、左上の時計と右上の電池残量を1分ごとに描き直します
- 1分ごとの描画のあいだは省電力の待機（suspend to RAM）で寝ます。Wi-Fi は画像を取るときだけつなぎます
- 夜中（日本時間 1:00〜6:59）は天気の更新も時計も止めて、「夜間停止中」と表示します
- 地点の緯度・経度は GitHub の Secrets に入れます。公開リポジトリにも画像にも地名は出ません

## 表示している内容

| 場所 | 内容 |
|---|---|
| 左上 | 時計（HH:MM）。Kindle 側が1分ごとに描きます |
| 右上 | 日付・曜日、電池残量、天気を更新した時刻 |
| 中央 | 今の天気・気温・体感温度、今日の最高・最低気温 |
| 情報の行 | 傘の目安（今後12時間の降水確率）、湿度、風速、気圧 |
| グラフ | 24時間の気温（線）と降水確率（棒）。警報・注意報が出ていると上に黒帯で表示 |
| 下段 | 5日間の予報 |

- 天気データ: [Open-Meteo](https://open-meteo.com/)（無料・APIキー不要、CC BY 4.0）
- 警報・注意報: [気象庁](https://www.jma.go.jp/)の防災情報のデータ
- 傘の目安: 今後12時間の降水確率が50%以上なら「傘あり」、雪の予報があれば「雪あり」
- レイアウトの参考: [lmarzen/esp32-weather-epd](https://github.com/lmarzen/esp32-weather-epd)
- Kindle 側の作りの参考: [pascalw/kindle-dash](https://github.com/pascalw/kindle-dash)

## しくみ

```mermaid
flowchart LR
    A["Open-Meteo<br>（天気）"] --> C
    B["気象庁<br>（警報・注意報）"] --> C
    C["GitHub Actions<br>render.py<br>30分ごとに画像を作る"] --> D["GitHub Pages<br>dashboard.png を公開"]
    D -- "毎時15分・45分に取得" --> E["Kindle（脱獄済み）<br>dash.sh"]
```

1. **GitHub Actions** が30分ごとに `render.py` を実行します。Open-Meteo から天気、気象庁から警報・注意報を取り、600x800 のグレースケール PNG を作ります
2. できた画像を **GitHub Pages** で公開します（`https://<ユーザー名>.github.io/kindle-dashboard/dashboard.png`）
3. **Kindle** の `dash.sh` が、毎時15分・45分に Wi-Fi をつないで画像を取り、FBInk で全面に描きます
4. Kindle は1分ごとに起きて時計と電池残量を描き直し、そのあいだは `rtcwake` で省電力の待機に入ります

> [!NOTE]
> GitHub Actions の定期実行（schedule）は GitHub 側の都合で遅れたり飛ばされたりすることがあり、天気の更新が数時間空く場合があります。すぐ更新したいときは、Actions の画面から手動実行（Run workflow）すると確実に動きます。

## 自分の Kindle で使うには

手順は3つに分かれています。順番に進めてください。

| 手順 | 内容 | 目安 |
|---|---|---|
| 1. [Kindle を脱獄する](docs/01_jailbreak.md) | WinterBreak で脱獄し、Jobman で自動アップデートを止める | 1時間 |
| 2. [画像を作る側を用意する](docs/02_server.md) | このリポジトリをフォークし、Secrets と GitHub Pages を設定する | 15分 |
| 3. [Kindle にダッシュボードを入れる](docs/03_kindle.md) | USB 経由の SSH でスクリプトを入れて起動する | 30分 |
| おまけ. [スリープ画面を変える](docs/04_screensaver.md) | スリープ画面を自作の画像にして、広告を消す | 15分 |

### AI に作業を頼む場合

このリポジトリには AI 向けの作業ルール [AGENTS.md](AGENTS.md) が入っています（Claude Code は [CLAUDE.md](CLAUDE.md) から読み込みます）。フォークしたリポジトリを開いて、たとえば次のように頼めば、手順書に沿って進めてくれるはずです。

```
docs/ の手順に沿って、私の Kindle をこのダッシュボードにしたい。
Kindle は USB で Mac につないである。表示する地点は ○○駅。
Kindle 本体での操作が必要なときは止まって、やることを具体的に指示して。
```

AGENTS.md には「書き込みや削除の前に必ず確認する」「Kindle 本体の操作が必要になったら止まって指示する」「座標をコミットしない」などのルールを書いてあります。

## 動作を確認した環境

- Kindle 10世代（2019年、広告つき）、ファームウェア 5.17.1.0.3
- WinterBreak v2.1.0、Jobman v1.3.0
- Mac（macOS）からの作業

ほかの機種でも考え方は同じですが、`kindle/dash.sh` には10世代用の値（画面サイズ、RTC のデバイス名、電源の状態を読むファイル）が入っています。詳しくは [docs/03_kindle.md](docs/03_kindle.md#ほかの機種で使う場合) を見てください。

## ファイル構成

| パス | 内容 |
|---|---|
| `render.py` | ダッシュボードの画像を作る（Python + Pillow） |
| `.github/workflows/dashboard.yml` | 30分ごとに画像を作って GitHub Pages に公開する |
| `fonts/` | 天気アイコンのフォント（Weather Icons） |
| `kindle/dash.sh` | Kindle 側の本体 |
| `kindle/dash_start.sh` | Kindle のライブラリから手動で始めるスクリプトレット |
| `kindle/dashboard.conf` | Kindle の起動時に自動で始める upstart の設定 |
| `kindle/screensaver/` | スリープ画面を差し替えるスクリプトレット（おまけ） |
| `docs/` | 手順書 |

## 注意

- 脱獄は Amazon の保証やサポートの対象外になる可能性があり、失敗すると Kindle が使えなくなるおそれもあります。自己責任で行ってください
- このプロジェクトは Amazon とも kindlemodding.org とも関係ありません
- 脱獄やツールの手順は変わることがあります。食い違うときは [kindlemodding.org](https://kindlemodding.org/) の内容を優先してください

## ライセンス

- このリポジトリのコード・ドキュメント: [MIT License](LICENSE)
- `fonts/weathericons-regular-webfont.ttf`: [Weather Icons](https://github.com/erikflowers/weather-icons) by Erik Flowers, SIL Open Font License 1.1（`fonts/OFL.txt`）
