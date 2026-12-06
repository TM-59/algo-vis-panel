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
docker build -t algo-vis-panel .   # 依存込みで再現可能に組む
```

## ローカルの試験

ローカル専用の試験の標準(M61、#8)。`make test` / `make test-<種別>` / `make check` は
手元の隔離 runner(`scripts/local_test.py` が呼び、追跡済みの写しを一時領域で回す)で回し、CTest(`--output-junit`)の JUnit と
`test-results/summary.json` を git 管理外へ書く。CI では回さない(CI は `docker build` の `make` だけ)。
GTK 3・PLplot のヘッダは要らない(`gtk_window` の build は CI と `make typecheck` が担う)。

| 入口                            | 中身                                                                                                                           |
| ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| `make test`(= `make test-unit`) | `tests/test_csv_data.c`: `csv_data.c` の `load_csv_data` を 1 ケース 1 プロセスで 5 件                                         |
| `make test-integration`         | `tests/run_program.py`: `sample` の出力と終了、`panel` を疑似端末(TERM=xterm、80x24)で起こしキー 1 つで終わること(2 件)        |
| `make test-perf`                | `tests/perf_csv_data.c`: `sample_data/sample.csv` の読み込み 10000 回を 3 回測り、中央値を上限 1000 ms(測る前に決めた)と比べる |
| `make check`                    | `test-plan.json` の全種別                                                                                                      |

ncurses の開発用ヘッダが system に無い PC(sudo なし)では、`apt-get download libncurses-dev libncurses6` を
`dpkg -x` で `~/.local/opt/ncurses-dev` に展開しておくと、Makefile がそこを使う。

実測(手元の WSL2、2026-12-06、gcc 14.3.0・ctest 4.4.5):

- unit: 5 件 pass、0.48 秒。故障注入(数値の行の読み取りを壊す)で fail 3、最新の summary も fail。
- integration: 2 件 pass、0.55 秒。故障注入(`panel` がキーを待たず終了 3)で fail 1。
- perf: 1 件 pass。中央値 31.6 ms(上限 1000 ms)、MAD 0.04 ms。故障注入(上限を 1 ms)で fail。
- mem: 6 件 pass。直す前の `load_csv_data`(#20)では `over_max_points` が global-buffer-overflow で fail 1。
- trace: 9 件 pass、要件 7・欠落・孤立・未知・未追従・未合格 0。故障注入(試験の無い要件を 1 つ足す)で incomplete。
  独立した 2 回(同じ seed 42、回ごとに別の写し・TMPDIR・build、ポートは使わない)で testcase の集合が一致。
  seed 42 と 7 で実行の順が変わり、同じ seed では同じ順になる。
