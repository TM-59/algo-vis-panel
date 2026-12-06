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

# ---- M61: ローカル専用の試験の標準(~/project-context/rules/test-standard.json) ----
# make test / make check は test-plan.json の種別を共通の隔離 runner(tm test)で回し、
# git 管理外の JUnit と test-results/summary.json を書く。CI では回さない(CI は docker build の make)。
# GTK 3・PLplot のヘッダは要らない(gtk_window の build は CI の docker build と make typecheck が担う)。
TM_TEST_PYTHON ?= python3.14
TM_TEST_CMAKE ?= cmake
TM_TEST_CTEST ?= ctest
TM_BUILD := .tm-build
TEST_CFLAGS := -std=c17 -O2 -Wall -Wextra -Werror
CTEST_RUN = "$(TM_TEST_CTEST)" --test-dir .tm-ctest -j 1 --output-on-failure

.PHONY: test test-unit tm-ctest test-tm-unit
test test-unit:
	$(TM_TEST_PYTHON) scripts/local_test.py unit
check:
	$(TM_TEST_PYTHON) scripts/local_test.py all

$(TM_BUILD):
	mkdir -p $@
$(TM_BUILD)/test_csv_data: tests/test_csv_data.c csv_data.c csv_data.h | $(TM_BUILD)
	$(CC) $(TEST_CFLAGS) -o $@ tests/test_csv_data.c csv_data.c

# 以下は runner が写しの中で呼ぶ。JUnit は ctest 自身の reporter(--output-junit)。
tm-ctest:
	mkdir -p test-results
	"$(TM_TEST_CMAKE)" -S tests -B .tm-ctest >/dev/null
test-tm-unit: tm-ctest $(TM_BUILD)/test_csv_data
	$(CTEST_RUN) -L '^unit$$' --output-junit "$(CURDIR)/test-results/unit.xml"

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
	$(CLANG_TIDY) panel.c sample.c tests/test_csv_data.c --warnings-as-errors='*' -- -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS)

typecheck: check-tool-versions
	$(STYLE_CC) -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS) -fsyntax-only gtk_window.c csv_data.c $(shell pkg-config --cflags $(PKGS))
	$(STYLE_CC) -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS) -fsyntax-only panel.c sample.c
	$(STYLE_CC) -std=c17 -Wall -Wextra -Werror $(STYLE_FLAGS) -fsyntax-only tests/test_csv_data.c

check-style: lint typecheck
