`npm ci`、LLVM 23.1.5、dockerfmt 1.0.0、hadolint 2.15.1、GTK 3・PLplot・ncurses の開発用パッケージが必要。
`make fmt` で整形し、`make check-style` で検査する。
`make test`(単体)・`make test-<種別>`・`make check`(ローカル専用の全種別)は共通の隔離 runner で回す(README「ローカルの試験」)。
GTK 3・PLplot のヘッダは試験に要らない。ncurses のヘッダは system か `~/.local/opt/ncurses-dev`。

実行形式 `gtk_window`・`panel`・`sample` は追跡しない(`.gitignore`・`.dockerignore`、#54)。`gtk_window` は `make`、`panel` は `cc panel.c -o panel -lncurses -lpanel`、`sample` は `cc sample.c -o sample` で組む。

## ブランチ

- 作業ブランチ → `dev`(開発・検証)への PR → 本番の取り込みは `dev` → `main` の PR(merge commit)だけ。`main` は本番で保護あり(PR 必須・force push と削除の禁止)。`main` へ直接 push しない。
