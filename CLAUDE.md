`npm ci`、LLVM 23.1.5、dockerfmt 1.0.0、hadolint 2.15.1、GTK 3・PLplot・ncurses の開発用パッケージが必要。
`make fmt` で整形し、`make check-style` で検査する。
`make test`(単体)・`make test-<種別>`・`make check`(ローカル専用の全種別)は共通の隔離 runner で回す(README「ローカルの試験」)。
GTK 3・PLplot のヘッダは試験に要らない。ncurses のヘッダは system か `~/.local/opt/ncurses-dev`。

追跡済み生成物 `gtk_window`: `make` で再生成。
追跡済み生成物 `panel`: `cc panel.c -o panel -lncurses -lpanel` で再生成。
追跡済み生成物 `sample`: `cc sample.c -o sample` で再生成。
