#include "csv_data.h"

#include <gtk/gtk.h>
#include <plplot.h>
#include <stdio.h>
#include <stdlib.h>

// draws the chart with PLplot
void plot_data() {
  // plinit();
  plenv(0.0, 13.0, 125000000.0, 127000000.0, 0, 0); // set the axis ranges
  pllab(xlabel, ylabel, "");                        // set the axis labels
  // plcol0(1); // set the color
  plline(num_points, x, y); // plot the data
  plend();
}

// callback that calls plend when the application exits
void on_app_destroy(GtkWidget *widget, gpointer data) {
  (void)widget;
  (void)data;
  // plend(); // shut down PLplot
  gtk_main_quit();
}

int main(void) {
  printf("Hello, world!\n");

  // load the CSV data
  load_csv_data("sample_data/sample.csv");

  // initialize PLplot here
  plsdev("xcairo"); // use the external Cairo device driver
  plinit();

  // plot the data with PLplot
  plot_data();

  // shut down PLplot
  plend();

  return 0;
}
