# 要件

コードと試験から起こした要件。各要件の試験は `tests/CMakeLists.txt` の CTest の名前の `[REQ-...]` で結び、
`make test-trace` が欠落・孤立・未知・変更の未追従を検査する。

## 誰が・どんな場面で

C で表示の道具(GTK 3 と PLplot のグラフ、ncurses の panel)を試す人が、CSV の 2 列を読んで折れ線にする処理を手元で確かめる。

## CSV の読み込み(`csv_data.c` の `load_csv_data`)

### REQ-csv-labels

1 行目の 2 つのセル(カンマ区切り)を x 軸と y 軸のラベルとして読む(各 99 文字まで)。

### REQ-csv-points

2 行目からの「数,数」の行を順に点として読み、最初の数でない行で止まる。それより前の点は残す。

### REQ-csv-unreadable

ファイルが開けない時と、1 行目にカンマが無い時は、エラーを標準エラーへ書き、点を 1 つも読まない。

### REQ-csv-capacity

点は `MAX_POINTS`(1000)までしか読まず、`x`・`y` の配列の外へ書かない(#20)。

### REQ-csv-load-time

`sample_data/sample.csv` の読み込み 10000 回の時間の中央値(3 回測る)が 1000 ms 以下(最初の測定の前に決めた上限)。

## 実行形式

### REQ-sample-greeting

`sample` は標準出力に `Hello, world!` の 1 行を書き、終了コード 0 で終わる。

### REQ-panel-terminal

`panel` は端末(TERM=xterm、80x24)に ncurses の panel で `Hello, Panel!` を描き、キーを 1 つ受けると終了コード 0 で終わる。
