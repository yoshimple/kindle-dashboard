# 2. 画像を作る側を用意する

GitHub Actions が30分ごとに `render.py` を実行し、できた画像を GitHub Pages で公開するようにします。サーバーや PC を動かしておく必要はありません。

## 1. リポジトリをフォークする

GitHub でこのリポジトリを **Fork** します。

- 定期実行と GitHub Pages を無料で使うために、フォークは**公開リポジトリ**のままにします（プライベートリポジトリでも動きますが、GitHub Pages を使うには有料プランが必要です）
- 公開リポジトリなので、**地点の緯度・経度や地名はコミットしないでください**。すべて Secrets に入れます

## 2. 地点を決める

### 緯度・経度

表示したい場所の緯度・経度を調べます。Google マップで地点を右クリックすると表示されます。小数点以下4桁（約10m）もあれば十分です。

### 気象庁の地域コード（警報・注意報を出す場合）

警報・注意報を表示しない場合は、この2つは設定しなくてかまいません（画像の黒帯が出なくなるだけです）。

1. 気象庁の地域コード表 <https://www.jma.go.jp/bosai/common/const/area.json> を開きます。
2. `class20s` の中から、市区町村名を探します。そのキー（7桁）が **`DASH_JMA_AREA`** です。
3. その項目の `parent` をたどります（`class15s` → `class10s` → `offices`）。たどり着いた `offices` のキー（6桁）が **`DASH_JMA_OFFICE`** です。

次のコマンドで、市区町村名からまとめて調べられます（例は東京都千代田区）。

```sh
curl -s https://www.jma.go.jp/bosai/common/const/area.json | python3 -c '
import json, sys
a = json.load(sys.stdin)
for code, c in a["class20s"].items():
    if c["name"] == sys.argv[1]:
        office = a["class10s"][a["class15s"][c["parent"]]["parent"]]["parent"]
        print("DASH_JMA_AREA =", code, " DASH_JMA_OFFICE =", office, a["offices"][office]["name"])
' 千代田区
# DASH_JMA_AREA = 1310100  DASH_JMA_OFFICE = 130000 東京都
```

## 3. Secrets を設定する

フォークしたリポジトリの **Settings → Secrets and variables → Actions → New repository secret** で、次の値を登録します。

| 名前 | 例 | 必須 |
|---|---|---|
| `DASH_LAT` | `35.6812` | 必須 |
| `DASH_LON` | `139.7671` | 必須 |
| `DASH_JMA_OFFICE` | `130000` | 警報を出すとき |
| `DASH_JMA_AREA` | `1310100` | 警報を出すとき |

GitHub CLI を使う場合は次のとおりです。

```sh
gh secret set DASH_LAT --body 35.6812
gh secret set DASH_LON --body 139.7671
gh secret set DASH_JMA_OFFICE --body 130000
gh secret set DASH_JMA_AREA --body 1310100
```

Secrets の値は Actions のログで `***` に置き換えられます。`render.py` は、取得に失敗したときも座標や地域コードの入った URL を表示しないようにしています。

## 4. GitHub Pages を有効にする

**Settings → Pages → Build and deployment → Source** を **GitHub Actions** にします。

## 5. 動かしてみる

1. **Actions** タブを開きます。フォークしたリポジトリでは、最初にワークフローを有効にするボタンが出るので押します。
2. 「render dashboard」を選び、**Run workflow** で手動実行します。
3. 1分ほどで終わったら、`https://<ユーザー名>.github.io/kindle-dashboard/dashboard.png` を開いて、画像が出るか確認します。

このURLは、[3. Kindle にダッシュボードを入れる](03_kindle.md)で使います。

## 手元で画像を作って確かめる

レイアウトを変えるときなどは、Mac で画像を作って確かめられます。

```sh
pip install pillow
DASH_LAT=35.6812 DASH_LON=139.7671 CLOCK_PREVIEW=1 python3 render.py preview.png
```

- `CLOCK_PREVIEW=1` を付けると、Kindle が時計を描く場所に今の時刻を入れます（実際の画像では空けてあります）
- フォントは、Mac ではヒラギノ、Actions（Ubuntu）では Noto Sans CJK を使います
- 座標は、`.gitignore` に入れてある `.local_env` などに書いておき、コミットしないようにします

## 実行の時刻を変える

`.github/workflows/dashboard.yml` の `cron` は **UTC** で書きます（日本時間から9時間引きます）。

```yaml
- cron: "5,35 0-15,22-23 * * *"   # 毎時5分・35分。日本時間 1:00〜6:59（UTC 16〜21時）は止める
- cron: "17 3 * * 1"              # 週1回、ワークフローを有効にし直す（下を参照）
```

夜間に止める時間を変えたら、Kindle 側の `NIGHT_START` / `NIGHT_END`（`kindle/dash.sh`）も合わせてください。

## 知っておくこと

- **定期実行は遅れたり飛ばされたりします。** GitHub の `schedule` は混雑すると数十分遅れたり、実行されないことがあります。混雑する0分・30分を避けて5分・35分にしていますが、それでも動かない日があります。Kindle は前回の画像を表示し続け、右上の「天気更新」の時刻で古さが分かります
- **60日間リポジトリに動きがないと、定期実行が自動で止まります。** 対策として、週1回の実行でワークフローを有効にし直しています（`actions: write` の権限を使います）
- Actions の利用時間は、公開リポジトリなら無料です
