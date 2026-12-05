# AGENTS.md

このリポジトリで作業する AI エージェント向けのルールです。ユーザーは、フォークしたこのリポジトリを使って、自分の Kindle を天気ダッシュボードにしようとしています。

## 進め方

1. まず `README.md` と `docs/` を読み、ユーザーがどこまで進んでいるかを確認する（脱獄済みか、Secrets は設定済みか、など）
2. 手順は `docs/01_jailbreak.md` → `docs/02_server.md` → `docs/03_kindle.md` の順。スリープ画面の差し替え（`docs/04_screensaver.md`）は任意
3. 脱獄の手順は [kindlemodding.org](https://kindlemodding.org/) を正とする。`docs/01_jailbreak.md` と食い違う場合は公式を優先し、食い違いをユーザーに伝える
4. ユーザーの言語で答える

## 必ず守ること

### Kindle を壊さない

- **作業前に、Kindle の中身を Mac にバックアップする**（`docs/01_jailbreak.md` の手順1）
- **ファイルの削除・上書き、システム領域（`mntroot rw` が必要な場所）への書き込みの前には、必ずユーザーに確認する**。何を消す・書き換えるのかを具体的に示す
- **Kindle 本体での操作が必要になったら、そこで止まって、ユーザーにやることを具体的に指示する**。ユーザーの報告を待ってから続ける
- **自動アップデートを止めるまでは、Wi-Fi が必要な手順以外は機内モードをオンにしておくよう案内する**。ファームウェアが 5.18.1 以降に上がると、WinterBreak で脱獄できなくなる
- 脱獄に使うファイルは、公式の GitHub リリースからだけダウンロードする。チェックサムが公開されていれば照合する
- WinterBreak は Mac 上で展開してからコピーする。隠しフォルダ `.active_content_sandbox` も必ずコピーする

### 公開リポジトリに個人情報を出さない

- **緯度・経度、地名、地域コードをコミットしない**。Secrets（`DASH_LAT` / `DASH_LON` / `DASH_JMA_OFFICE` / `DASH_JMA_AREA`）にだけ入れる。手元で試すときの値は `.gitignore` 済みの `.local_env` などに置く
- 座標の入った URL をログやエラーメッセージに出さない（`render.py` はそうしている。改造するときも守る）
- README などに載せる画像は、ユーザーの地点ではない場所（例: 東京駅）で作る。ユーザーが撮った写真を使う場合は、部屋や手、本の題名などが写っていないか確認する
- git の author にメールアドレスを出したくない場合は、GitHub の noreply アドレスを使う

## 知っておくべき落とし穴

- **macOS から Kindle（FAT）にコピーすると、`._*` の AppleDouble ファイルができる**。`documents` にできた `._xxx.sh` は偽のスクリプトレットとしてライブラリに並ぶ。コピーのたびに消すか、SSH の `cat > ファイル` で書き込む
- 日本語のファイル名の一部（NFD）は macOS から読めず、バックアップで失敗することがある。Send to Kindle の本なら再ダウンロードできる
- `diskutil eject` が `loginwindow` に拒否されることがある。そのときはユーザーに Finder から取り出してもらう
- 最近の脱獄（hdnext）では KUAL / MRPI は古い方式で使わない。アプリはスクリプトレット（`documents/*.sh`、先頭に `# Name:` と `# Author:`）と KPM（`;kpm install ...`）で入れる
- Jobman の SSH は、初期設定では root / パスワード `kindle`。作業は USB SSH を使う。Wi-Fi SSH を勧めるならパスワードを変えさせる
- Mac 側は「RNDIS/Ethernet Gadget」に `192.168.15.x` の IP を手入力で設定する必要がある（Kindle は `192.168.15.244`）
- **USB 接続中に `rtcwake` で待機に入ると Kindle が再起動する**。`dash.sh` は `/sys/class/power_supply/bd71827_ac/online` と powerd の `isCharging` の両方で判定している（満充電だと `isCharging` が 0 になることがある）
- FBInk は TTF の文字が枠に収まらないと何も描かない（エラーも出ない）
- upstart の `framework_ready` は通常画面（`lab126_gui`）が始まるたびに来る。起動時だけの処理にはガードが要る
- GitHub Actions の `schedule` は遅れたり飛ばされたりする。60日間動きがないと止まるので、週1回ワークフローを有効にし直している
- Kindle の画面は SSH から `head -c 486400 /dev/fb0` で取れる（10世代は1行608バイト x 800行、8bit グレー）。表示の確認に使える

## ファイル

- `render.py`: 画像の生成。`DASH_LAT=.. DASH_LON=.. CLOCK_PREVIEW=1 python3 render.py out.png` で手元で確認できる
- `.github/workflows/dashboard.yml`: 30分ごとの生成と Pages への公開。cron は UTC
- `kindle/dash.sh`: Kindle 側の本体。`URL=` をユーザーの Pages の URL に変える
- `kindle/dash_start.sh`, `kindle/dashboard.conf`: 手動起動のスクリプトレットと、起動時の自動起動
- `kindle/screensaver/`: スリープ画面を差し替えるスクリプトレット
