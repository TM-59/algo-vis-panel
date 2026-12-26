# Requirements

Requirements derived from the code and the tests. Each requirement is linked to its tests by the `[REQ-...]` marker in the CTest names in `tests/CMakeLists.txt`,
and `make test-trace` checks for missing, orphan, unknown and stale links.

## Who and when

Someone trying out C display tools (GTK 3 and PLplot charts, the ncurses panel) checks locally how two CSV columns are read and drawn as a line chart.

## Reading the CSV (`load_csv_data` in `csv_data.c`)

### REQ-csv-labels

Read the two cells of the first line (comma separated) as the x-axis and y-axis labels (up to 99 characters each).

### REQ-csv-points

Read the "number,number" lines from the second line on as points, in order, and stop at the first line that is not a number. Points read before it are kept.

### REQ-csv-unreadable

When the file cannot be opened, or the first line has no comma, write an error to standard error and read no points.

### REQ-csv-capacity

Read at most `MAX_POINTS` (1000) points and never write outside the `x` and `y` arrays (#20).

### REQ-csv-load-time

The median time (measured 3 times) of 10000 reads of `sample_data/sample.csv` is 1000 ms or less (a limit fixed before the first measurement).

## Executables

### REQ-sample-greeting

`sample` writes one line, `Hello, world!`, to standard output and exits with code 0.

### REQ-panel-terminal

`panel` draws `Hello, Panel!` with an ncurses panel in a terminal (TERM=xterm, 80x24) and exits with code 0 after receiving one key.
