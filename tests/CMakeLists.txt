# M61: ローカル専用の試験を CTest の testcase として登録する(1 ケース = 1 testcase)。
# ラベルが種別: unit。実行は `make test`(tm test の隔離した写しの中で `make test-tm-<kind>`)。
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

foreach(case
    reads_labels_and_points
    stops_at_first_bad_row
    header_without_comma_reads_nothing
    missing_file_keeps_zero_points
    sample_csv_loads)
  tm_check("csv_data ${case}" "unit" "${BUILD}/test_csv_data" "${case}")
endforeach()
