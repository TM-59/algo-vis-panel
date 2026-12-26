#include "csv_data.h"

#include <stdio.h>

double x[MAX_POINTS];
double y[MAX_POINTS];
int num_points = 0;
char xlabel[100], ylabel[100]; // holds the label names

void load_csv_data(const char *filename) {
  FILE *file = fopen(filename, "r");
  if (!file) {
    perror("File opening failed");
    return;
  }

  // read the label names
  if (fscanf(file, "%99[^,],%99[^\n]\n", xlabel, ylabel) != 2) {
    perror("Failed to read labels");
    fclose(file);
    return;
  }

  printf("num_points: %d\n", num_points);
  printf("MAX_POINTS: %d\n", MAX_POINTS);

  while (num_points < MAX_POINTS &&
         fscanf(file, "%lf,%lf", &x[num_points], &y[num_points]) == 2) {
    num_points++;
  }

  fclose(file);
}
