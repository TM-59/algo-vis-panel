```
シンプルなコンパイル
gcc sample.c -o sample && ./sample
他のコンパイル
gcc panel.c -o panel -lncurses -lpanel && ./panel
gcc `pkg-config --cflags gtk+-3.0` gtk_window.c csv_data.c -o gtk_window `pkg-config --libs gtk+-3.0`
gcc $(pkg-config --cflags gtk+-3.0 plplot) gtk_window.c csv_data.c -o gtk_window $(pkg-config --libs gtk+-3.0 plplot)
./gtk_window

このディレクトリで、UbuntuやDebian系のディストリビューションでよく使用される開発ツールとライブラリをインストール実行
sudo apt-get update
sudo apt-get install build-essential libncurses5-dev libncursesw5-dev git cmake pkg-config
sudo apt-get install libgtk-3-dev
sudo apt-get install libplplot-dev
sudo apt-get install libplplot-dev plplot-driver-cairo
```

## ビルド

```bash
make            # ローカル(要: libgtk-3-dev libplplot-dev)
make check      # 構文検査だけ
docker build -t algo-vis-panel .   # 依存込みで再現可能に組む
```
