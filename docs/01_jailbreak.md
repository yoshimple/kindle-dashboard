# 1. Kindle を脱獄する

[kindlemodding.org](https://kindlemodding.org/) の WinterBreak の手順に沿って脱獄し、Jobman で自動アップデートを止めます。ここに書いているのは、2026年12月に Kindle 10世代（ファームウェア 5.17.1.0.3）で実際に行った手順です。公式ページと食い違うときは、公式ページを優先してください。

- 公式の手順: [WinterBreak](https://kindlemodding.org/jailbreaking/WinterBreak/) / [What's Next](https://kindlemodding.org/jailbreaking/whats-next/)
- 使うファイルは公式の GitHub リリースからだけダウンロードします: [KindleModding/WinterBreak](https://github.com/KindleModding/WinterBreak/releases)

> [!WARNING]
> WinterBreak は**ファームウェア 5.18.1 以降では使えません**。自動アップデートで上がってしまうと脱獄できなくなるので、Wi-Fi が必要な手順以外は**機内モードをオンのまま**にしてください。Jobman で自動アップデートを止めたあとは、Wi-Fi を使って大丈夫です。

## 0. 始める前に確かめること

1. Kindle の **設定 → 端末オプション → 端末情報** でファームウェアのバージョンを確認します。5.18.1 より前であれば進めます。
2. [Jailbreaking Wizard](https://kindlemodding.org/) で、自分の機種とバージョンに合う脱獄方法が WinterBreak であることを確認します。
3. Kindle を Amazon アカウントに登録しておきます（ストアを開く手順があるためです）。
4. Kindle の機内モードをオンにします（画面上部をタップ →「機内モード」）。
5. **データ転送ができる USB ケーブル**で Kindle を Mac につなぎます。Finder に「Kindle」が出れば OK です。充電専用のケーブルや USB ハブでは認識されないことがあります。

## 1. バックアップを取る

脱獄の前に、Kindle の中身を丸ごと Mac にコピーしておきます。

```sh
rsync -a --exclude .Spotlight-V100 --exclude .fseventsd /Volumes/Kindle/ ~/kindle-backup/$(date +%Y%m%d)/
```

- 日本語のファイル名の一部（濁点が分解された形式で記録されたもの）は、macOS から読めずにエラーになることがあります。Send to Kindle で送った本などは Amazon のクラウドから再ダウンロードできるので、気にしなくて大丈夫です。

## 2. ストレージを埋める（推奨）

ストアを開くと機内モードが解除されるので、そのあいだに自動アップデートが落ちてくるおそれがあります。公式ページでは、事前にダミーファイルで**空き容量を 50〜90MB くらいまで減らしておく**ことを勧めています（アップデートファイルが入る余地をなくすためです）。

```sh
df -m /Volumes/Kindle                       # 空き容量を確認
mkdir /Volumes/Kindle/fill_disk
mkfile 500m /Volumes/Kindle/fill_disk/fill_1.bin   # 空きが 70MB くらいになるまで数を増やす
```

脱獄して自動アップデートを止めたら、`fill_disk` フォルダごと削除します。

## 3. WinterBreak をコピーする

1. Kindle の機内モードがオンになっていることを確認し、**Kindle を再起動**します（設定 → 端末オプション → 再起動）。
2. 起動したら、もう一度 USB で Mac につなぎます。
3. GitHub のリリースから `WinterBreak.tar.gz` をダウンロードし、**Mac 上で展開**します。Kindle の上で直接展開すると失敗することがあります。
   ```sh
   mkdir ~/winterbreak && tar -xzf ~/Downloads/WinterBreak.tar.gz -C ~/winterbreak
   ls -a ~/winterbreak    # .active_content_sandbox  apps  mesquito
   ```
4. 展開したものを Kindle の一番上にコピーします。隠しフォルダ **`.active_content_sandbox` も必ずコピー**してください。Finder では隠しフォルダが見えないので、ターミナルでコピーするのが確実です。
   ```sh
   rsync -a ~/winterbreak/ /Volumes/Kindle/
   ```
   `.active_content_sandbox/store/resource/cachedResources/` の `index.html` と `secondaryStore.html` は上書きされます（手順1のバックアップに入っています）。
5. macOS は、コピーしたファイルの横に `._` で始まる小さな隠しファイル（AppleDouble）を作ります。不要なので消しておきます。
   ```sh
   find /Volumes/Kindle -name '._*' -not -path '*/.Spotlight-V100/*' -print   # まず一覧を見る
   find /Volumes/Kindle -name '._*' -not -path '*/.Spotlight-V100/*' -delete
   ```
6. Finder で Kindle を取り出し、USB ケーブルを抜きます。

## 4. WinterBreak を実行する（Kindle 本体での操作）

1. 機内モードはオンのまま、ホーム画面右上の**カートのアイコン（ストア）**をタップします。
2. 「機内モードをオフにしますか？」と聞かれたら**「はい」**を選び、Wi-Fi につなぎます。
3. Mesquito の画面が出たら、**WinterBreak のアイコン**をタップします。
4. 30秒ほどで画面に文字がたくさん流れ、表示が再起動すれば成功です。文字が出ずにストアが出るだけなら、手順3からやり直します。
5. 終わったら、**すぐに機内モードをオンに戻します**。
6. 文字が流れたら、もう一度 WinterBreak をタップする必要はありません。Kindle を再起動します。

## 5. 脱獄できたか確かめる

USB で Mac につなぎ、次のことを確認します。

```sh
cat /Volumes/Kindle/documents/JAILBROKEN.txt   # "You are jailbroken!" と出れば成功
ls /Volumes/Kindle/libkh/bin/fbink             # 画面に描くためのツール。ダッシュボードで使う
ls /Volumes/Kindle/update*.bin 2>/dev/null     # 何も出なければ、アップデートは落ちてきていない
```

## 6. Jobman を入れて自動アップデートを止める

最近の脱獄（公式で「hdnext」と呼ばれる方式）では、KUAL と MRPI は古い方式とされていて使いません。代わりに、パッケージマネージャーの **KPM** と、脱獄の管理ツールの **Jobman** を使います。

1. Kindle を取り出し、機内モードをオフにして Wi-Fi につなぎます。
2. ホーム画面上部の検索バーに `;kpm update` と入力して決定します（行頭の半角セミコロンも必要です）。
3. 続けて `;kpm install jobman` と入力して決定します。少しすると、ライブラリに「Jobman」が追加されます。
4. ライブラリの「Jobman」をタップして起動します（検索バーに `;kpm launch jobman` と入力しても起動できます）。

   <img src="images/jobman.png" width="300" alt="Jobman のメニュー">

5. **Update Blocking** を開き、「OTA updates are currently **disabled**.」と出ていれば、自動アップデートは止まっています。「Enable OTA Updates」は押さないでください。
6. 自動アップデートが止まっていることを確認できたら、Mac から `fill_disk` フォルダを削除して、空き容量を元に戻します。その前に、ルートに `update*.bin` がないことも確認してください。

ここまでで脱獄は終わりです。Jobman で自動アップデートを止めたので、これ以降は機内モードをオフにしたままで大丈夫です。ときどき Jobman の Update Blocking が「disabled」のままになっているか確認してください。

## スクリプトレットについて

脱獄後は、`documents` フォルダに置いた `.sh` ファイルが、ライブラリに本と同じように並び、タップすると実行されます（スクリプトレット）。ファイルの先頭に次のように書くと、その名前で表示されます。

```sh
#!/bin/sh
# Name: Dashboard Start
# Author: kindle-break
```

このプロジェクトでは、ダッシュボードの開始（`Dashboard Start`）とスリープ画面の差し替え（`Screensaver Apply` / `Screensaver Restore`）をスクリプトレットにしています。

<img src="images/kindle_home.png" width="420" alt="ホーム画面のライブラリに並んだスクリプトレット">

> [!NOTE]
> Mac から `documents` にファイルをコピーすると、`._dash_start.sh` のような AppleDouble ファイルもできて、偽のスクリプトレットとしてライブラリに並んでしまいます。コピーしたら `._*` を消すか、[3. Kindle にダッシュボードを入れる](03_kindle.md)のように SSH 経由で書き込んでください。

次は [2. 画像を作る側を用意する](02_server.md) に進みます。
