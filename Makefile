# Build gtk_window.c. pkg-config finds GTK and PLplot.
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

# ---- M61: local-only test standard (#8) ----
# make test / make check run the kinds in test-plan.json on the common isolated runner (tm test)
# and write the JUnit and test-results/summary.json outside git. They do not run in CI (CI runs make in docker build).
# GTK 3 and PLplot headers are not needed (the gtk_window build is covered by docker build in CI and make typecheck).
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
# Memory: AddressSanitizer (including LeakSanitizer) and UndefinedBehaviorSanitizer. Stop at the first finding.
# Link the runtimes statically (no LD_LIBRARY_PATH needed on machines without a system gcc).
# The static libubsan uses the C++ runtime, so link the libstdc++ shared object by name.
SAN_CFLAGS := -std=c17 -O1 -g -Wall -Wextra -Werror -fno-omit-frame-pointer \
  -fsanitize=address,undefined -fno-sanitize-recover=all -static-libasan -static-libubsan
SAN_LDLIBS ?= -l:libstdc++.so.6
$(TM_BUILD)/test_csv_data_san: tests/test_csv_data.c csv_data.c csv_data.h | $(TM_BUILD)
	$(CC) $(SAN_CFLAGS) -o $@ tests/test_csv_data.c csv_data.c $(SAN_LDLIBS)
$(TM_BUILD)/perf_csv_data: tests/perf_csv_data.c csv_data.c csv_data.h | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) -o $@ tests/perf_csv_data.c csv_data.c
$(TM_BUILD)/sample: sample.c | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) -o $@ sample.c
# ncurses development headers: if the system has none, use ~/.local/opt/ncurses-dev, made by extracting
# apt-get download libncurses-dev libncurses6 with dpkg -x (no sudo). The runner isolates HOME, so the real HOME comes from getent.
NCURSES_PREFIX ?= $(if $(wildcard /usr/include/ncurses.h),,$(wildcard $(shell getent passwd "$$(id -u)" | cut -d: -f6)/.local/opt/ncurses-dev/usr))
NCURSES_LIBDIR = $(NCURSES_PREFIX)/lib/x86_64-linux-gnu
comma := ,
PANEL_CFLAGS = $(if $(NCURSES_PREFIX),-I$(NCURSES_PREFIX)/include)
PANEL_LDFLAGS = $(if $(NCURSES_PREFIX),-L$(NCURSES_LIBDIR) -Wl$(comma)-rpath$(comma)$(NCURSES_LIBDIR) -Wl$(comma)-rpath-link$(comma)/usr/lib/x86_64-linux-gnu)
$(TM_BUILD)/panel: panel.c | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) $(PANEL_CFLAGS) -o $@ panel.c $(PANEL_LDFLAGS) -lncurses -lpanel

# The runner calls the targets below inside its copy. The JUnit comes from ctest's own reporter (--output-junit).
tm-ctest:
	mkdir -p test-results
	"$(TM_TEST_CMAKE)" -S tests -B .tm-ctest >/dev/null
test-tm-unit: tm-ctest $(TM_BUILD)/test_csv_data
	$(CTEST_RUN) -L '^unit$$' --output-junit "$(CURDIR)/test-results/unit.xml"
# Integration: build sample and panel and start them in separate processes (tests/run_program.py; panel runs in a pseudo terminal)
test-tm-integration: tm-ctest $(TM_BUILD)/sample $(TM_BUILD)/panel
	$(CTEST_RUN) -L '^integration$$' --output-junit "$(CURDIR)/test-results/integration.xml"
# Performance: time 10000 reads of sample.csv 3 times (tests/perf_csv_data.c). The median, MAD and each run go to
# test-results/perf-metrics.json, and the runner copies them into the summary metrics. The 1000 ms limit was fixed before measuring
test-tm-perf: tm-ctest $(TM_BUILD)/perf_csv_data
	$(CTEST_RUN) -L '^perf$$' --output-junit "$(CURDIR)/test-results/perf.xml"
# Memory: run every unit case on the sanitizer build (.tm-build/test_csv_data_san)
test-tm-mem: tm-ctest $(TM_BUILD)/test_csv_data_san
	$(CTEST_RUN) -L '^mem$$' --output-junit "$(CURDIR)/test-results/mem.xml"
# Requirement trace: run the unit, integration and perf tests whose names carry [REQ-...] in an order shuffled with the runner seed
# (ctest --schedule-random-seed). The runner joins the [REQ-...] in the JUnit names with docs/requirements.md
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
