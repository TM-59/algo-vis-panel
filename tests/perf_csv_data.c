// 性能: gtk_window が読む sample_data/sample.csv を load_csv_data で読む。
// 1 回に LOADS 回くり返し、RUNS 回測り、中央値を測る前に決めた上限と比べる。
// 使い方: perf_csv_data <csv> <metrics.json>
// metrics.json は test-summary.schema.json の metrics の形(runner が読む)。
#define _POSIX_C_SOURCE 200809L

#include "../csv_data.h"

#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define RUNS 3
#define LOADS 10000
// 測る前に決めた中央値の上限(ミリ秒、10000 回の読み込みの合計)。
#define BUDGET_MS 1000.0

static double now_ms(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec * 1000.0 + (double)t.tv_nsec / 1e6;
}

static int by_value(const void *a, const void *b) {
  double d = *(const double *)a - *(const double *)b;
  return (d > 0) - (d < 0);
}

int main(int argc, char **argv) {
  if (argc != 3) {
    fprintf(stderr, "usage: %s <csv> <metrics.json>\n", argv[0]);
    return 2;
  }
  // load_csv_data は 1 回ごとに 2 行を標準出力へ書くので、測定中は捨てる。
  if (!freopen("/dev/null", "w", stdout)) {
    perror("freopen");
    return 2;
  }
  double runs[RUNS];
  int expected = -1;
  for (int r = 0; r < RUNS; r++) {
    double start = now_ms();
    for (int i = 0; i < LOADS; i++) {
      num_points = 0; // 読み込みは num_points から続けて足すので、毎回空にする
      load_csv_data(argv[1]);
      if (expected < 0) {
        expected = num_points;
      }
      if (num_points != expected || num_points == 0) {
        fprintf(stderr, "load %d read %d points, expected %d\n", i, num_points,
                expected);
        return 1;
      }
    }
    runs[r] = now_ms() - start;
  }
  double sorted[RUNS];
  double deviation[RUNS];
  for (int r = 0; r < RUNS; r++) {
    sorted[r] = runs[r];
  }
  qsort(sorted, RUNS, sizeof sorted[0], by_value);
  double median = sorted[RUNS / 2];
  for (int r = 0; r < RUNS; r++) {
    deviation[r] = sorted[r] > median ? sorted[r] - median : median - sorted[r];
  }
  qsort(deviation, RUNS, sizeof deviation[0], by_value);
  double mad = deviation[RUNS / 2];
  int pass = median <= BUDGET_MS;

  FILE *out = fopen(argv[2], "w");
  if (!out) {
    perror(argv[2]);
    return 2;
  }
  fprintf(out,
          "{\"metrics\": [\n"
          "  {\"name\": \"perf.load_sample_csv_10000_median\", \"status\": "
          "\"%s\", \"value\": %.3f, \"unit\": \"ms\", \"threshold\": %.1f, "
          "\"comparison\": \"le\", \"reason\": null},\n"
          "  {\"name\": \"perf.load_sample_csv_10000_mad\", \"status\": "
          "\"observed\", \"value\": %.3f, \"unit\": \"ms\", \"threshold\": "
          "null, \"comparison\": null, \"reason\": "
          "\"median-absolute-deviation-of-the-runs\"}",
          pass ? "pass" : "fail", median, BUDGET_MS, mad);
  for (int r = 0; r < RUNS; r++) {
    fprintf(out,
            ",\n  {\"name\": \"perf.load_sample_csv_10000_run%d\", \"status\": "
            "\"observed\", \"value\": %.3f, \"unit\": \"ms\", \"threshold\": "
            "null, \"comparison\": null, \"reason\": \"single-run-of-three\"}",
            r + 1, runs[r]);
  }
  fprintf(out, "\n]}\n");
  if (fclose(out) != 0) {
    perror(argv[2]);
    return 2;
  }
  fprintf(stderr,
          "runs %.3f %.3f %.3f ms, median %.3f ms, mad %.3f ms, "
          "budget %.1f ms\n",
          runs[0], runs[1], runs[2], median, mad, BUDGET_MS);
  return pass ? 0 : 1;
}
