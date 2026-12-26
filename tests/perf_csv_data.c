// Performance: read sample_data/sample.csv, the file gtk_window reads, with load_csv_data.
// Repeat LOADS times per run, measure RUNS runs, and compare the median with a limit fixed before measuring.
// Usage: perf_csv_data <csv> <metrics.json>
// metrics.json has the shape of metrics in test-summary.schema.json (the runner reads it).
#define _POSIX_C_SOURCE 200809L

#include "../csv_data.h"

#include <stdio.h>
#include <stdlib.h>
#include <time.h>

#define RUNS 3
#define LOADS 10000
// Median limit fixed before measuring (milliseconds, total of 10000 reads).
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
  // load_csv_data writes 2 lines to standard output per call, so discard them while measuring.
  if (!freopen("/dev/null", "w", stdout)) {
    perror("freopen");
    return 2;
  }
  double runs[RUNS];
  int expected = -1;
  for (int r = 0; r < RUNS; r++) {
    double start = now_ms();
    for (int i = 0; i < LOADS; i++) {
      num_points = 0; // reads append from num_points, so reset it every time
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
