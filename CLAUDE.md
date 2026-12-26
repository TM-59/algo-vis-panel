Requires `npm ci`, LLVM 23.1.5, dockerfmt 1.0.0, hadolint 2.15.1, and the development packages for GTK 3, PLplot and ncurses.
Format with `make fmt` and check with `make check-style`.
`make test` (unit), `make test-<kind>` and `make check` (every local-only kind) run on the common isolated runner (README "Local tests").
The tests do not need the GTK 3 or PLplot headers. The ncurses headers come from the system or from `~/.local/opt/ncurses-dev`.

The executables `gtk_window`, `panel` and `sample` are not tracked (`.gitignore`, `.dockerignore`, #54). Build `gtk_window` with `make`, `panel` with `cc panel.c -o panel -lncurses -lpanel`, and `sample` with `cc sample.c -o sample`.

## Branches

- Working branch → PR into `dev` (development and verification) → production is updated only by a PR from `dev` into `main` (merge commit). `main` is production and protected (PR required, force push and deletion forbidden). Do not push to `main` directly.
