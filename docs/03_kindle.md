# 3. Kindle にダッシュボードを入れる

Jobman の USB SSH で Mac から Kindle に入り、`kindle/` のスクリプトを置いて起動します。

## 1. USB 経由の SSH をつなぐ

1. Kindle を USB で Mac につなぎ、ライブラリから **Jobman** を起動します。
2. **SSH & USB Networking → Enable USB SSH** を押します。有効にしているあいだ、Kindle は USB ストレージとしては見えなくなります。
3. Jobman の画面に Kindle の IP アドレス（初期設定は `192.168.15.244`）とパスワードが出ます。
4. Mac の **システム設定 → ネットワーク** に「RNDIS/Ethernet Gadget」が出てきます。**詳細 → TCP/IP** で「IPv4の構成」を「手入力」にし、次のように設定します。
   - IP アドレス: `192.168.15.201`（Kindle と同じ `192.168.15.x` で、Kindle と違う番号）
   - サブネットマスク: `255.255.255.0`
5. ターミナルで接続します。
   ```sh
   ssh root@192.168.15.244
   ```

### SSH のセキュリティ

Jobman の SSH は、初期設定では **root で、パスワード `kindle` のまま**ログインできます。

- **USB SSH**: USB でつないだ機器からしか入れないので、実質的な危険はほとんどありません。作業はこちらを使ってください
- **Wi-Fi SSH**: 同じ Wi-Fi にいる人や機器なら、誰でもパスワード `kindle` で root として入れます。使う場合は、少なくとも `/mnt/us/jobman/ssh/etc/config.toml` の `PASSWORD` を長いランダムな文字列に変えてください
  - 同じファイルの `ALLOW_PASSWORD_LOGIN = false` で、鍵でしかログインできないようにもできます。Jobman の SSH はホームが `/mnt/us` なので、鍵は `/mnt/us/.ssh/authorized_keys` に置くことになります（このプロジェクトでは試していません）
- ダッシュボードは自分から画像を取りに行くだけなので、SSH は要りません。作業が終わったら SSH はオフにしてかまいません

## 2. ファイルを置く

ダッシュボードの画像の URL を、自分の GitHub Pages のものに書き換えます。

```sh
# kindle/dash.sh の URL= の行
URL=https://<ユーザー名>.github.io/kindle-dashboard/dashboard.png
```

Mac のターミナルで、リポジトリのフォルダから実行します。`scp` ではなく `ssh ... 'cat > ファイル'` で書き込むと、macOS の `._*` ファイルができません。

```sh
K=root@192.168.15.244
ssh $K 'mkdir -p /mnt/us/dashboard'
ssh $K 'cat > /mnt/us/dashboard/dash.sh && chmod +x /mnt/us/dashboard/dash.sh' < kindle/dash.sh
ssh $K 'cat > /mnt/us/documents/dash_start.sh' < kindle/dash_start.sh
```

起動時に自動で始めたい場合は、upstart の設定も置きます。**ここだけはシステム領域（読み取り専用のルートファイルシステム）への書き込み**になるので、`mntroot rw` で書き込めるようにして、終わったら `mntroot ro` で戻します。

```sh
ssh $K 'mntroot rw && cat > /etc/upstart/dashboard.conf; mntroot ro' < kindle/dashboard.conf
```

| ファイル | Kindle 上の置き場所 | 役割 |
|---|---|---|
| `dash.sh` | `/mnt/us/dashboard/dash.sh` | 本体。ログは同じフォルダの `dash.log` |
| `dash_start.sh` | `/mnt/us/documents/dash_start.sh` | ライブラリの「Dashboard Start」から手動で始める |
| `dashboard.conf` | `/etc/upstart/dashboard.conf` | Kindle の起動時に1回だけ自動で始める（なくても動きます） |

`/mnt/us` は、USB ストレージとして Mac から見える場所と同じです。

## 3. 動かす

1. Kindle の時刻とタイムゾーンが日本時間になっていることを確認します（時計と夜間停止に使います）。時刻そのものは、画像を取るたびに `ntpdate` で合わせます。
2. Kindle が Wi-Fi につながる状態にしておきます（機内モードはオフ）。
3. Jobman で SSH をオフにし、**USB ケーブルを抜きます**。
4. ライブラリの **Dashboard Start** をタップします。数秒で通常の画面が消え、ダッシュボードが表示されます。

<img src="images/kindle_dashboard.png" width="300" alt="Kindle に表示したダッシュボード">

### 終わらせ方

- 待機中に**電源ボタン**を押すか、**USB ケーブルを挿す**と、「ホームに戻っています…」と出て、1〜2分で通常の画面に戻ります
- 電池が5%以下になったときも、自動で終わります

### 自動起動

`dashboard.conf` を置いた場合、Kindle を起動して約1分後に、自動でダッシュボードが始まります。次のときは始まりません。

- USB ストレージの `dashboard` フォルダに `AUTOSTART_OFF` というファイルがある（自動起動を止めたいときに作ります）
- 起動したときに USB ケーブルがつながっている

自動起動をやめるときは、`/etc/upstart/dashboard.conf` を削除します（これも `mntroot rw` が必要です）。

## dash.sh の主な設定

`kindle/dash.sh` の先頭で変えられます。

| 変数 | 初期値 | 内容 |
|---|---|---|
| `URL` | （自分の Pages の URL） | 取りに行く画像 |
| `FETCH_MINUTES` | `"15 45"` | 毎時この分に画像を取りに行く。Actions の実行（5分・35分）より少しあとにする |
| `NIGHT_START` / `NIGHT_END` | `1` / `7` | この時間帯（1:00〜6:59）は止める |
| `LOW_BATTERY` | `20` | これ未満で、電池残量を黒の太字にして「要充電」を付ける |
| `EMPTY_BATTERY` | `5` | これ以下で終了する |

## 電池について

- **電池だけで使う前提**です。USB をつないだまま（充電中）だと、省電力の待機に入らず普通に待ちます
- 1分ごとに起きて時計を描き、あいだは `rtcwake` で省電力の待機に入ります。Wi-Fi は画像を取るときだけつなぎ、取り終えたら切ります
- 実行中はフロントライトを消します（待機のたびにライトが消えたり点いたりして、明るさが脈打つように見えるため）。終わると元の明るさに戻します

## 困ったとき

ログは `/mnt/us/dashboard/dash.log` にあります（USB ストレージの `dashboard/dash.log`）。

| 症状 | 原因と対処 |
|---|---|
| 「天気更新」の時刻が古いまま | GitHub の定期実行が遅れているか、止まっています。Actions タブで実行の履歴を確認し、必要なら手動で実行します。`dash.log` に `fetch same` と出ていれば、Kindle は取りに行けていて、画像が更新されていないだけです |
| `dash.log` に `wifi: not connected` | Kindle が Wi-Fi につながっていません。機内モードと Wi-Fi の設定を確認します |
| 画面が固まって戻らない | 電源ボタンを40秒ほど長押しすると、強制的に再起動します |
| USB をつないだら Kindle が再起動した | USB 接続中に `rtcwake` の待機に入ると、Kindle が再起動します。`dash.sh` は電源の状態を見て、充電中は待機しないようにしています |

## 実装で気をつけていること（改造するときに）

- **FBInk は、TTF の文字が指定した枠に収まらないと、何も描きません**（エラーも出ません）。時計の文字は `px=96` までにしています
- 時計は `padding=BOTH` で枠の背景も一緒に塗り、1回の書き換えで描きます（消してから描くと、ちらつきます）。15分ごとに画面全体を点滅させて書き換え、残像を消します
- upstart の `framework_ready` は、起動時だけでなく、通常の画面（`lab126_gui`）が始まるたびに来ます。ダッシュボードを終えたあとにまた自動で始まらないよう、`/tmp/dashboard_autostarted` で1回だけにしています
- 二重に起動しないよう、`flock` でロックしています
- 公衆 Wi-Fi のログイン画面などを取ってきても表示しないよう、PNG かどうかを確かめてから使います

## ほかの機種で使う場合

`dash.sh` には Kindle 10世代用の値が入っています。ほかの機種では、少なくとも次の点を確認してください。

| 項目 | 10世代の値 | 確認のしかた |
|---|---|---|
| 画面サイズ | 600x800。フレームバッファは1行608バイト（`head -c 486400 /dev/fb0`） | `cat /sys/class/graphics/fb0/virtual_size /sys/class/graphics/fb0/stride` |
| RTC | `/dev/rtc1` | `ls /dev/rtc*` |
| USB 接続の判定 | `/sys/class/power_supply/bd71827_ac/online` | `ls /sys/class/power_supply/` |
| フォント | `/usr/java/lib/fonts/` の Amazon Ember、TBGothic | `ls /usr/java/lib/fonts/` |

画面サイズが違う場合は、`render.py` の `W, H` と各部の座標、`dash.sh` の時計と電池残量の位置も変える必要があります。
