# gtk_window.c のビルド。pkg-config で GTK と PLplot の在り処を引く。
CC      ?= cc
CFLAGS  ?= -O2 -Wall -Wextra
PKGS    := gtk+-3.0 plplot
CFLAGS  += $(shell pkg-config --cflags $(PKGS))
LDLIBS  += $(shell pkg-config --libs $(PKGS)) -lm

.PHONY: all clean fmt lint typecheck check-style check-tool-versions
all: gtk_window

gtk_window: gtk_window.c csv_data.c csv_data.h
	$(CC) $(CFLAGS) -o $@ gtk_window.c csv_data.c $(LDLIBS)

clean:
	rm -f gtk_window
	rm -rf .tm-build .tm-ctest

# ---- M61: ローカル専用の試験の標準(#8) ----
# make test / make check は test-plan.json の種別を共通の隔離 runner(tm test)で回し、
# git 管理外の JUnit と test-results/summary.json を書く。CI では回さない(CI は docker build の make)。
# GTK 3・PLplot のヘッダは要らない(gtk_window の build は CI の docker build と make typecheck が担う)。
TM_TEST_PYTHON ?= python3.14
TM_TEST_CMAKE ?= cmake
TM_TEST_CTEST ?= ctest
TM_BUILD := .tm-build
TEST_CFLAGS := -std=c17 -O2 -Wall -Wextra -Werror
CTEST_RUN = "$(TM_TEST_CTEST)" --test-dir .tm-ctest -j 1 --output-on-failure

.PHONY: test test-unit test-integration test-perf test-mem test-trace tm-ctest test-tm-unit test-tm-integration test-tm-perf test-tm-mem test-tm-trace
test test-unit:
	$(TM_TEST_PYTHON) scripts/local_test.py unit
test-integration:
	$(TM_TEST_PYTHON) scripts/local_test.py integration
test-perf:
	$(TM_TEST_PYTHON) scripts/local_test.py perf
test-mem:
	$(TM_TEST_PYTHON) scripts/local_test.py mem
test-trace:
	$(TM_TEST_PYTHON) scripts/local_test.py trace
check:
	$(TM_TEST_PYTHON) scripts/local_test.py all

$(TM_BUILD):
	mkdir -p $@
$(TM_BUILD)/test_csv_data: tests/test_csv_data.c csv_data.c csv_data.h | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) -o $@ tests/test_csv_data.c csv_data.c
# メモリ: AddressSanitizer(LeakSanitizer を含む)と UndefinedBehaviorSanitizer。最初の検出で止める。
# 実行時ライブラリは静的に結ぶ(gcc を system に入れていない端末でも LD_LIBRARY_PATH が要らない)。
# 静的な libubsan は C++ の実行時を使うので libstdc++ の実体を名前で結ぶ。
SAN_CFLAGS := -std=c17 -O1 -g -Wall -Wextra -Werror -fno-omit-frame-pointer \
  -fsanitize=address,undefined -fno-sanitize-recover=all -static-libasan -static-libubsan
SAN_LDLIBS ?= -l:libstdc++.so.6
$(TM_BUILD)/test_csv_data_san: tests/test_csv_data.c csv_data.c csv_data.h | $(TM_BUILD)
	$(CC) $(SAN_CFLAGS) -o $@ tests/test_csv_data.c csv_data.c $(SAN_LDLIBS)
$(TM_BUILD)/perf_csv_data: tests/perf_csv_data.c csv_data.c csv_data.h | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) -o $@ tests/perf_csv_data.c csv_data.c
$(TM_BUILD)/sample: sample.c | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) -o $@ sample.c
# ncurses の開発用ヘッダ: system に無ければ、apt-get download libncurses-dev libncurses6 を dpkg -x で
# 展開した ~/.local/opt/ncurses-dev(sudo なし)を使う。runner は HOME を隔離するので本当の HOME は getent で引く。
NCURSES_PREFIX ?= $(if $(wildcard /usr/include/ncurses.h),,$(wildcard $(shell getent passwd "$$(id -u)" | cut -d: -f6)/.local/opt/ncurses-dev/usr))
NCURSES_LIBDIR = $(NCURSES_PREFIX)/lib/x86_64-linux-gnu
comma := ,
PANEL_CFLAGS = $(if $(NCURSES_PREFIX),-I$(NCURSES_PREFIX)/include)
PANEL_LDFLAGS = $(if $(NCURSES_PREFIX),-L$(NCURSES_LIBDIR) -Wl$(comma)-rpath$(comma)$(NCURSES_LIBDIR) -Wl$(comma)-rpath-link$(comma)/usr/lib/x86_64-linux-gnu)
$(TM_BUILD)/panel: panel.c | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) $(PANEL_CFLAGS) -o $@ panel.c $(PANEL_LDFLAGS) -lncurses -lpanel

# 以下は runner が写しの中で呼ぶ。JUnit は ctest 自身の reporter(--output-junit)。
tm-ctest:
	mkdir -p test-results
	"$(TM_TEST_CMAKE)" -S tests -B .tm-ctest >/dev/null
test-tm-unit: tm-ctest $(TM_BUILD)/test_csv_data
	$(CTEST_RUN) -L '^unit$$' --output-junit "$(CURDIR)/test-results/unit.xml"
# 結合: sample と panel を build して別プロセスで起こす(tests/run_program.py。panel は疑似端末の中)
test-tm-integration: tm-ctest $(TM_BUILD)/sample $(TM_BUILD)/panel
	$(CTEST_RUN) -L '^integration$$' --output-junit "$(CURDIR)/test-results/integration.xml"
# 性能: sample.csv の読み込み 10000 回を 3 回測る(tests/perf_csv_data.c)。中央値・MAD・各回を
# test-results/perf-metrics.json に書き、runner が summary の metrics に取り込む。上限 1000 ms は測る前に決めた
test-tm-perf: tm-ctest $(TM_BUILD)/perf_csv_data
	$(CTEST_RUN) -L '^perf$$' --output-junit "$(CURDIR)/test-results/perf.xml"
# メモリ: 単体の全ケースを sanitizer つきの build(.tm-build/test_csv_data_san)で回す
test-tm-mem: tm-ctest $(TM_BUILD)/test_csv_data_san
	$(CTEST_RUN) -L '^mem$$' --output-junit "$(CURDIR)/test-results/mem.xml"
# 要件の対応: 名前に [REQ-...] を持つ単体・結合・性能の試験を、runner の seed で順序を乱して回す
# (ctest --schedule-random-seed)。runner が JUnit の名前の [REQ-...] を docs/requirements.md と結ぶ
SCHEDULE = $(if $(TM_TEST_SEED),--schedule-random --schedule-random-seed $(TM_TEST_SEED))
test-tm-trace: tm-ctest $(TM_BUILD)/test_csv_data $(TM_BUILD)/sample $(TM_BUILD)/panel $(TM_BUILD)/perf_csv_data
	$(CTEST_RUN) -L '^trace$$' $(SCHEDULE) --output-junit "$(CURDIR)/test-results/trace.xml"

CLANG_FORMAT ?= clang-format
CLANG_TIDY ?= clang-tidy
STYLE_CC ?= clang
DOCKERFMT ?= dockerfmt
HADOLINT ?= hadolint
STYLE_FLAGS ?=
PRETTIER := ./node_modules/.bin/prettier
SOURCES = $(shell git ls-files '*.c')
DOCS = $(shell git ls-files '*.md' '*.json' '*.yaml' '*.yml')

check-tool-versions:
	$(CLANG_FORMAT) --version | grep -Eq '(^| )23\.1\.5($$| )'
	$(CLANG_TIDY) --version | grep -Eq '(^| )23\.1\.5($$| )'
	$(STYLE_CC) --version | grep -Eq '(^| )23\.1\.5($$| )'
	$(DOCKERFMT) version | grep -Eq '(^| )v?1\.0\.0($$| )'
	$(HADOLINT) --version | grep -Eq '(^| )2\.15\.1($$| )'
	test "$$($(PRETTIER) --version)" = 3.10.1

fmt: check-tool-versions
	$(CLANG_FORMAT) -i $(SOURCES)
	$(DOCKERFMT) --write Dockerfile
	$(PRETTIER) --parser yaml --write .clang-format .clang-tidy
	$(PRETTIER) --write $(DOCS) package.json

lint: check-tool-versions
	$(CLANG_FORMAT) --dry-run --Werror $(SOURCES)
	$(DOCKERFMT) --check Dockerfile
	$(HADOLINT) --failure-threshold warning Dockerfile
	$(PRETTIER) --parser yaml --check .clang-format .clang-tidy
	$(PRETTIER) --check $(DOCS) package.json
	$(CLANG_TIDY) gtk_window.c csv_data.c --warnings-as-errors='*' -- -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS) $(shell pkg-config --cflags $(PKGS))
	$(CLANG_TIDY) panel.c sample.c tests/test_csv_data.c tests/perf_csv_data.c --warnings-as-errors='*' -- -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS)

typecheck: check-tool-versions
	$(STYLE_CC) -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS) -fsyntax-only gtk_window.c csv_data.c $(shell pkg-config --cflags $(PKGS))
	$(STYLE_CC) -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS) -fsyntax-only panel.c sample.c
	$(STYLE_CC) -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS) -fsyntax-only tests/test_csv_data.c tests/perf_csv_data.c

check-style: lint typecheck
