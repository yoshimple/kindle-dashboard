"""Kindle 10世代用の天気・日付ダッシュボード画像（600x800, 8bitグレースケールPNG）を作る。

天気は Open-Meteo（無料・APIキー不要）から取得する。地点の緯度・経度は環境変数
DASH_LAT / DASH_LON で渡す（公開リポジトリにはコミットしない）。
レイアウトは lmarzen/esp32-weather-epd を参考にしている。
アイコンは Weather Icons (erikflowers/weather-icons, SIL OFL 1.1)。
使い方: DASH_LAT=.. DASH_LON=.. python3 render.py [出力パス]
  CLOCK_PREVIEW=1 を付けると、Kindleが描く時計の位置に現在時刻を入れて確認できる。
"""
import json
import os
import sys
import time
import urllib.request
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

from PIL import Image, ImageDraw, ImageFont

W, H = 600, 800
WEEKDAYS = "月火水木金土日"
BLACK, DARK, MID, LIGHT = 0, 70, 140, 200
HERE = Path(__file__).parent

FONT_CANDIDATES = {
    "regular": [
        "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc",
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    ],
    "bold": [
        "/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc",
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
    ],
    "icon": [str(HERE / "fonts/weathericons-regular-webfont.ttf")],
}
ICON = {
    "sunny": "\uf00d", "clear_night": "\uf02e", "partly": "\uf002", "partly_night": "\uf081",
    "cloudy": "\uf013", "fog": "\uf014", "drizzle": "\uf01c", "rain": "\uf019",
    "showers": "\uf01a", "snow": "\uf01b", "sleet": "\uf0b5", "thunder": "\uf01e",
    "umbrella": "\uf084", "humidity": "\uf07a", "wind": "\uf050", "barometer": "\uf079",
}

_font_cache = {}


def font(kind, size):
    key = (kind, size)
    if key not in _font_cache:
        path = next((p for p in FONT_CANDIDATES[kind] if Path(p).exists()), None)
        if path is None:
            raise FileNotFoundError(f"フォントが見つかりません: {FONT_CANDIDATES[kind]}")
        _font_cache[key] = ImageFont.truetype(path, size)
    return _font_cache[key]


def weather(code, is_day=True):
    """WMO天気コード -> (日本語表記, アイコン)"""
    if code == 0:
        return "晴れ", ICON["sunny"] if is_day else ICON["clear_night"]
    if code in (1, 2):
        return "晴れ時々くもり", ICON["partly"] if is_day else ICON["partly_night"]
    if code == 3:
        return "くもり", ICON["cloudy"]
    if code in (45, 48):
        return "霧", ICON["fog"]
    if 51 <= code <= 57:
        return "霧雨", ICON["drizzle"]
    if code in (66, 67):
        return "みぞれ", ICON["sleet"]
    if 61 <= code <= 65:
        return "雨", ICON["rain"]
    if 80 <= code <= 82:
        return "にわか雨", ICON["showers"]
    if 71 <= code <= 77 or code in (85, 86):
        return "雪", ICON["snow"]
    if code >= 95:
        return "雷雨", ICON["thunder"]
    return "不明", ICON["cloudy"]


def fetch_forecast(lat, lon):
    url = (
        "https://api.open-meteo.com/v1/forecast"
        f"?latitude={lat}&longitude={lon}&timezone=Asia%2FTokyo&forecast_days=6&wind_speed_unit=ms"
        "&current=temperature_2m,apparent_temperature,weather_code,relative_humidity_2m,wind_speed_10m,surface_pressure,is_day"
        "&hourly=temperature_2m,precipitation_probability"
        "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
    )
    for attempt in range(3):  # 一時的な通信エラーに備えて3回まで試す
        try:
            with urllib.request.urlopen(url, timeout=30) as res:
                return json.load(res)
        except Exception as e:  # URLに座標が入るので、エラー表示にURLを出さない
            err = type(e).__name__
            time.sleep(10 * (attempt + 1))
    sys.exit(f"天気の取得に失敗しました: {err}")


# 時計の描画領域 (left, top, right, bottom)。ここは空けておき、Kindle側が1分ごとに時刻を描く。
CLOCK_BOX = (20, 8, 330, 104)
CLOCK_TOP, CLOCK_BASELINE = 29, 83


def draw_header(d, now, clock_preview=False):
    if clock_preview:  # Mac上での見た目確認用。本番ではKindleが描く
        d.text((33, CLOCK_BASELINE), f"{now:%H:%M}", font=font("bold", 76), fill=BLACK, anchor="ls")
    # Kindleが描く時計の数字は上端 y=29・下端 y=83（実機の画面から計測）。
    # 日付の上端を29に、更新時刻の基準線を83にそろえ、日付は収まる範囲で最大にする。
    date = f"{now.month}月{now.day}日 {WEEKDAYS[now.weekday()]}"
    for size in range(60, 30, -1):
        left, top, right, bottom = d.textbbox((0, 0), date, font=font("bold", size), anchor="ls")
        if bottom - top <= 42 and right - left <= W - 28 - 270:
            break
    digit_top = d.textbbox((0, 0), str(now.month), font=font("bold", size), anchor="ls")[1]  # 数字の上端でそろえる
    d.text((W - 28, CLOCK_TOP - digit_top), date, font=font("bold", size), fill=BLACK, anchor="rs")
    d.text((W - 28, CLOCK_BASELINE), f"{now:%H:%M} 天気更新", font=font("regular", 12), fill=MID, anchor="rs")
    d.line((28, 110, W - 28, 110), fill=BLACK, width=3)


def draw_current(d, cur, daily):
    label, icon = weather(cur["weather_code"], cur["is_day"] == 1)
    d.text((120, 210), icon, font=font("icon", 130), fill=BLACK, anchor="mm")
    d.text((W - 28, 245), f"{cur['temperature_2m']:.0f}°", font=font("bold", 120), fill=BLACK, anchor="rs")
    d.text((W - 28, 290), f"{label}・体感 {cur['apparent_temperature']:.0f}°", font=font("bold", 28), fill=BLACK, anchor="rs")
    d.text((120, 310), f"最高 {daily['temperature_2m_max'][0]:.0f}°  最低 {daily['temperature_2m_min'][0]:.0f}°",
           font=font("regular", 24), fill=BLACK, anchor="mm")


def draw_info(d, cur, daily):
    cells = [
        (ICON["umbrella"], f"{daily['precipitation_probability_max'][0]}%", "降水確率"),
        (ICON["humidity"], f"{cur['relative_humidity_2m']}%", "湿度"),
        (ICON["wind"], f"{cur['wind_speed_10m']:.0f}m/s", "風速"),
        (ICON["barometer"], f"{cur['surface_pressure']:.0f}", "気圧 hPa"),
    ]
    top, cw = 340, (W - 56) / 4
    d.line((28, top, W - 28, top), fill=LIGHT, width=1)
    for n, (icon, value, label) in enumerate(cells):
        x = 28 + cw * n
        d.text((x + 24, top + 38), icon, font=font("icon", 30), fill=DARK, anchor="mm")
        d.text((x + 48, top + 40), value, font=font("bold", 28), fill=BLACK, anchor="lm")
        d.text((x + cw / 2, top + 78), label, font=font("regular", 18), fill=DARK, anchor="mm")
    d.line((28, top + 100, W - 28, top + 100), fill=LIGHT, width=1)


def draw_hourly(d, hourly, now):
    """今後24時間の気温（折れ線）と降水確率（棒）"""
    now_key = now.strftime("%Y-%m-%dT%H:00")
    start = next((i for i, t in enumerate(hourly["time"]) if t >= now_key), 0)
    idx = list(range(start, min(start + 25, len(hourly["time"]))))
    temps = [hourly["temperature_2m"][i] for i in idx]
    probs = [hourly["precipitation_probability"][i] or 0 for i in idx]

    left, right, top, bottom = 40, W - 40, 495, 612
    d.text((28, 470), "24時間の気温と降水確率", font=font("regular", 20), fill=DARK, anchor="ls")
    step = (right - left) / (len(idx) - 1)
    lo, hi = min(temps), max(temps)
    span = max(hi - lo, 4)

    def ty(t):
        return bottom - 20 - (t - lo) / span * (bottom - top - 50)

    for n, p in enumerate(probs):  # 降水確率の棒（背景）
        x = left + step * n
        if p > 0:
            d.rectangle((x - step / 2 + 1, bottom - p / 100 * (bottom - top), x + step / 2 - 1, bottom), fill=LIGHT)
    pts = [(left + step * n, ty(t)) for n, t in enumerate(temps)]
    d.line(pts, fill=BLACK, width=3, joint="curve")
    d.line((left - 10, bottom, right + 10, bottom), fill=BLACK, width=2)
    for n in range(0, len(idx), 3):
        x, y = pts[n]
        d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=BLACK)
        d.text((x, y - 10), f"{temps[n]:.0f}°", font=font("bold", 20), fill=BLACK, anchor="ms")
        d.text((x, bottom + 22), f"{int(hourly['time'][idx[n]][11:13])}時", font=font("regular", 18), fill=BLACK, anchor="mm")
        if probs[n] >= 10:
            d.text((x, bottom - 6), f"{probs[n]}%", font=font("regular", 15), fill=DARK, anchor="ms")


def draw_daily(d, daily, now):
    top, n_days = 672, 5
    d.line((28, top - 12, W - 28, top - 12), fill=BLACK, width=2)
    cw = (W - 56) / n_days
    for n in range(n_days):
        x = 28 + cw * n + cw / 2
        day = datetime.fromisoformat(daily["time"][n])
        name = "今日" if n == 0 else "明日" if n == 1 else WEEKDAYS[day.weekday()]
        _, icon = weather(daily["weather_code"][n])
        d.text((x, top + 10), name, font=font("bold", 22), fill=BLACK, anchor="mm")
        d.text((x, top + 54), icon, font=font("icon", 36), fill=BLACK, anchor="mm")
        d.text((x, top + 90), f"{daily['temperature_2m_max'][n]:.0f}°", font=font("bold", 24), fill=BLACK, anchor="rm")
        d.text((x + 4, top + 90), f"/{daily['temperature_2m_min'][n]:.0f}°", font=font("regular", 20), fill=DARK, anchor="lm")
        d.text((x, top + 116), f"☂{daily['precipitation_probability_max'][n]}%", font=font("regular", 18), fill=DARK, anchor="mm")


def render(data, now, clock_preview=False):
    img = Image.new("L", (W, H), 255)
    d = ImageDraw.Draw(img)
    draw_header(d, now, clock_preview)
    draw_current(d, data["current"], data["daily"])
    draw_info(d, data["current"], data["daily"])
    draw_hourly(d, data["hourly"], now)
    draw_daily(d, data["daily"], now)
    return img


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else HERE / "dashboard.png")
    data = fetch_forecast(os.environ["DASH_LAT"], os.environ["DASH_LON"])
    now = datetime.now(ZoneInfo("Asia/Tokyo")).replace(tzinfo=None)
    render(data, now, os.environ.get("CLOCK_PREVIEW") == "1").save(out, optimize=True)
    print(out)


if __name__ == "__main__":
    main()
