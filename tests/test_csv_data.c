// Unit: check load_csv_data in csv_data.c in a separate process per case.
// Usage: test_csv_data <case> (CTest registers one case at a time).
// Temporary files are created in TMPDIR (a per-run temporary directory under tm test) and removed.
#define _POSIX_C_SOURCE 200809L

#include "../csv_data.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static int failures = 0;

static void expect(int ok, const char *what) {
  if (!ok) {
    fprintf(stderr, "FAIL: %s\n", what);
    failures++;
  }
}

// Create a temporary file with the given content and put its name in path.
static void write_temp(char *path, size_t size, const char *content) {
  const char *dir = getenv("TMPDIR");
  snprintf(path, size, "%s/csv_data_XXXXXX", dir && *dir ? dir : "/tmp");
  int fd = mkstemp(path);
  if (fd < 0) {
    perror("mkstemp");
    exit(2);
  }
  FILE *file = fdopen(fd, "w");
  if (!file || fputs(content, file) < 0 || fclose(file) != 0) {
    perror("write temp");
    exit(2);
  }
}

static void reads_labels_and_points(void) {
  char path[4096];
  write_temp(path, sizeof path, "Month,Population\n1,2.5\n3,-4\n");
  load_csv_data(path);
  unlink(path);
  expect(strcmp(xlabel, "Month") == 0, "x label is the first header cell");
  expect(strcmp(ylabel, "Population") == 0,
         "y label is the second header cell");
  expect(num_points == 2, "two data rows become two points");
  expect(x[0] == 1.0 && y[0] == 2.5, "first point");
  expect(x[1] == 3.0 && y[1] == -4.0, "second point");
}

static void stops_at_first_bad_row(void) {
  char path[4096];
  write_temp(path, sizeof path, "a,b\n1,2\nx,y\n3,4\n");
  load_csv_data(path);
  unlink(path);
  expect(num_points == 1,
         "reading stops at the first row that is not two numbers");
  expect(x[0] == 1.0 && y[0] == 2.0, "the row before it is kept");
}

static void header_without_comma_reads_nothing(void) {
  char path[4096];
  write_temp(path, sizeof path, "only-one-label\n1,2\n");
  load_csv_data(path);
  unlink(path);
  expect(num_points == 0, "no points when the header has no comma");
}

static void missing_file_keeps_zero_points(void) {
  char path[4096];
  write_temp(path, sizeof path, "");
  unlink(path);
  load_csv_data(path);
  expect(num_points == 0, "no points when the file does not exist");
}

// Rows beyond the limit are not read (a synthetic file of 1005 rows).
// make test-mem watches that reading stops at MAX_POINTS and never writes outside the arrays.
static void over_max_points(void) {
  char path[4096];
  static char content[32 * (MAX_POINTS + 5) + 8];
  size_t used = (size_t)snprintf(content, sizeof content, "a,b\n");
  for (int i = 0; i < MAX_POINTS + 5; i++) {
    used += (size_t)snprintf(content + used, sizeof content - used, "%d,%d\n",
                             i, 2 * i);
  }
  write_temp(path, sizeof path, content);
  load_csv_data(path);
  unlink(path);
  expect(num_points == MAX_POINTS, "reading stops at MAX_POINTS");
  expect(x[MAX_POINTS - 1] == MAX_POINTS - 1, "last kept x");
  expect(y[MAX_POINTS - 1] == 2 * (MAX_POINTS - 1), "last kept y");
}

// sample_data/sample.csv, the file gtk_window actually reads.
// The number of points is counted from the file's lines.
static void sample_csv_loads(void) {
  const char *path = "sample_data/sample.csv";
  FILE *file = fopen(path, "r");
  if (!file) {
    perror(path);
    exit(2);
  }
  int lines = 0;
  int c;
  int last = '\n';
  while ((c = fgetc(file)) != EOF) {
    if (c == '\n') {
      lines++;
    }
    last = c;
  }
  if (last != '\n') {
    lines++;
  }
  fclose(file);
  load_csv_data(path);
  expect(strcmp(xlabel, "Month") == 0, "sample x label");
  expect(strcmp(ylabel, "Population") == 0, "sample y label");
  expect(num_points == lines - 1, "every row after the header is a point");
}

int main(int argc, char **argv) {
  static const struct {
    const char *name;
    void (*run)(void);
  } cases[] = {
      {"reads_labels_and_points", reads_labels_and_points},
      {"stops_at_first_bad_row", stops_at_first_bad_row},
      {"header_without_comma_reads_nothing",
       header_without_comma_reads_nothing},
      {"missing_file_keeps_zero_points", missing_file_keeps_zero_points},
      {"over_max_points", over_max_points},
      {"sample_csv_loads", sample_csv_loads},
  };
  if (argc != 2) {
    fprintf(stderr, "usage: %s <case>\n", argv[0]);
    return 2;
  }
  for (size_t i = 0; i < sizeof cases / sizeof cases[0]; i++) {
    if (strcmp(argv[1], cases[i].name) == 0) {
      cases[i].run();
      return failures ? 1 : 0;
    }
  }
  fprintf(stderr, "unknown case: %s\n", argv[1]);
  return 2;
}
