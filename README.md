```
Simple build
gcc sample.c -o sample && ./sample
Other builds
gcc panel.c -o panel -lncurses -lpanel && ./panel
gcc `pkg-config --cflags gtk+-3.0` gtk_window.c csv_data.c -o gtk_window `pkg-config --libs gtk+-3.0`
gcc $(pkg-config --cflags gtk+-3.0 plplot) gtk_window.c csv_data.c -o gtk_window $(pkg-config --libs gtk+-3.0 plplot)
./gtk_window

Install the development tools and libraries commonly used on Ubuntu and other Debian-based distributions (run in this directory)
sudo apt-get update
sudo apt-get install build-essential libncurses5-dev libncursesw5-dev git cmake pkg-config
sudo apt-get install libgtk-3-dev
sudo apt-get install libplplot-dev
sudo apt-get install libplplot-dev plplot-driver-cairo
```

## Build

The executables (`gtk_window`, `panel`, `sample`) are not in the repository. After cloning, build them with one of the following.

```bash
make            # local (requires libgtk-3-dev libplplot-dev)
docker build -t algo-vis .   # reproducible build with the dependencies included
```

## Local tests

Local-only test standard (M61, #8). `make test` / `make test-<kind>` / `make check` run on a local isolated
runner (called by `scripts/local_test.py`; it runs a copy of the tracked files in a temporary directory) and write the CTest (`--output-junit`) JUnit and
`test-results/summary.json` outside git. They do not run in CI (CI only runs `make` inside `docker build`).
GTK 3 and PLplot headers are not needed (the `gtk_window` build is covered by CI and `make typecheck`).

| Entry point                      | What it runs                                                                                                                                          |
| -------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| `make test` (= `make test-unit`) | `tests/test_csv_data.c`: 5 cases of `load_csv_data` in `csv_data.c`, one process per case                                                             |
| `make test-integration`          | `tests/run_program.py`: the output and exit of `sample`, and `panel` started in a pseudo terminal (TERM=xterm, 80x24) exiting after one key (2 cases) |
| `make test-perf`                 | `tests/perf_csv_data.c`: times 10000 reads of `sample_data/sample.csv` 3 times and compares the median with a 1000 ms limit (fixed before measuring)  |
| `make check`                     | every kind in `test-plan.json`                                                                                                                        |

On a PC without the ncurses development headers in the system (and without sudo), extract `apt-get download libncurses-dev libncurses6`
with `dpkg -x` into `~/.local/opt/ncurses-dev`; the Makefile uses it from there.

Measured (local WSL2, 2026-12-06, gcc 14.3.0, ctest 4.4.5):

- unit: 5 pass, 0.48 s. With an injected fault (breaking the parsing of number rows): 3 fail, and the latest summary is fail too.
- integration: 2 pass, 0.55 s. With an injected fault (`panel` exits with 3 without waiting for a key): 1 fail.
- perf: 1 pass. Median 31.6 ms (limit 1000 ms), MAD 0.04 ms. With an injected fault (a 1 ms limit): fail.
- mem: 6 pass. On `load_csv_data` before the fix (#20), `over_max_points` failed with a global-buffer-overflow (1 fail).
- trace: 9 pass, 7 requirements, and 0 missing, orphan, unknown, stale or not passed. With an injected fault (adding a requirement without a test): incomplete.
  Two independent runs (same seed 42, a separate copy, TMPDIR and build per run, no ports) produced the same set of testcases.
  Seeds 42 and 7 give different run orders, and the same seed gives the same order.

Final acceptance (#18, 2026-12-06):

- Before/after comparison: `test-compare.json` pins the test sources (Makefile, test-plan.json, `tests/`) on both sides, and the product stays at each commit.
  - unit (baseline `9b2ba52` → `6d7f84a`, 3 runs each, seed 42): pass. 6 cases on both sides, the same set of testcases and the same conditions. Median seconds 0.2647 → 0.2647 (tolerance 0.2916). Coverage was not measured (null).
  - mem (same baseline and head): the baseline has 1 fail in `over_max_points` (before the #20 fix) and head has 6 pass. Because the baseline is not green, the comparison verdict is fail; it is kept as a record of the fix's effect.
- Plan vs actual: 6 child issues (#13 to #18) and 1 derived bug (#20) were closed in 3 PRs, as planned. GTK 3 and PLplot headers were not installed on this machine; the `gtk_window` build is checked by `docker build` in CI. clang-tidy 23.1.5 and dockerfmt were not available locally, so `make lint` is unverified.
