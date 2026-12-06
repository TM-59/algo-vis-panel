# M61: ローカル専用の試験を CTest の testcase として登録する(1 ケース = 1 testcase)。
# ラベルが種別: unit・integration・perf・mem、trace は名前に要件の [REQ-...] を持つ物。
# 実行は `make test` ほか(tm test の隔離した写しの中で `make test-tm-<kind>`)。
# 試験の実行形式は Makefile が .tm-build/ に build してから ctest を回す。
cmake_minimum_required(VERSION 3.20)
project(algo_vis_panel_checks NONE)
enable_testing()
get_filename_component(ROOT "${CMAKE_CURRENT_LIST_DIR}/.." ABSOLUTE)
set(BUILD "${ROOT}/.tm-build")

function(tm_check name labels)
  add_test(NAME "${name}" COMMAND ${ARGN})
  set_tests_properties("${name}" PROPERTIES WORKING_DIRECTORY "${ROOT}" LABELS "${labels}" TIMEOUT 60)
endfunction()

# 単体のケースと、各ケースが確かめる要件(docs/requirements.md)
set(CASES
  "reads_labels_and_points|[REQ-csv-labels] [REQ-csv-points]"
  "stops_at_first_bad_row|[REQ-csv-points]"
  "header_without_comma_reads_nothing|[REQ-csv-unreadable]"
  "missing_file_keeps_zero_points|[REQ-csv-unreadable]"
  "over_max_points|[REQ-csv-capacity]"
  "sample_csv_loads|[REQ-csv-labels] [REQ-csv-points]")
foreach(entry IN LISTS CASES)
  string(REPLACE "|" ";" parts "${entry}")
  list(GET parts 0 case)
  list(GET parts 1 reqs)
  tm_check("csv_data ${case} ${reqs}" "unit;trace" "${BUILD}/test_csv_data" "${case}")
  # mem: 同じケースを AddressSanitizer・LeakSanitizer・UndefinedBehaviorSanitizer つきで
  tm_check("csv_data ${case} under sanitizers" "mem" "${BUILD}/test_csv_data_san" "${case}")
  set_tests_properties("csv_data ${case} under sanitizers" PROPERTIES
    ENVIRONMENT "ASAN_OPTIONS=detect_leaks=1:halt_on_error=1;UBSAN_OPTIONS=halt_on_error=1:print_stacktrace=1")
endforeach()

if(DEFINED ENV{TM_TEST_PYTHON})
  set(TM_PYTHON "$ENV{TM_TEST_PYTHON}")
else()
  find_program(TM_PYTHON NAMES python3.14 python3 REQUIRED)
endif()
tm_check("sample prints the greeting [REQ-sample-greeting]" "integration;trace" "${TM_PYTHON}" tests/run_program.py sample "${BUILD}/sample")
tm_check("panel draws in a terminal and exits on a key [REQ-panel-terminal]" "integration;trace" "${TM_PYTHON}" tests/run_program.py panel "${BUILD}/panel")
tm_check("csv_data load time of sample.csv [REQ-csv-load-time]" "perf;trace" "${BUILD}/perf_csv_data" sample_data/sample.csv test-results/perf-metrics.json)
