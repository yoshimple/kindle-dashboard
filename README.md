# kindle-dashboard

Kindle (10th gen, 600x800) 用の天気・日付ダッシュボード画像を生成する。
GitHub Actions が30分ごと（毎時5分・35分。日本時間 1:00〜6:59 は停止）に `render.py` を実行し、
GitHub Pages に `dashboard.png` として公開する。

- 天気データ: [Open-Meteo](https://open-meteo.com/) (CC BY 4.0)、警報・注意報: [気象庁](https://www.jma.go.jp/)
- 地点の緯度・経度はリポジトリの Secrets `DASH_LAT` / `DASH_LON` で渡す
- 警報・注意報は気象庁のデータ。府県予報区・市町村のコードは Secrets `DASH_JMA_OFFICE` / `DASH_JMA_AREA` で渡す
- 傘の目安は今後12時間の降水確率（50%以上で「傘あり」、降雪があれば「雪あり」）
- 左上の時計の領域は空けてあり、Kindle 側で描画する
- レイアウト参考: [lmarzen/esp32-weather-epd](https://github.com/lmarzen/esp32-weather-epd)

## ライセンス

- `fonts/weathericons-regular-webfont.ttf`: [Weather Icons](https://github.com/erikflowers/weather-icons) by Erik Flowers, SIL Open Font License 1.1 (`fonts/OFL.txt`)
