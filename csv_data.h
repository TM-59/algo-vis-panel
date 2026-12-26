#ifndef CSV_DATA_H
#define CSV_DATA_H

#define MAX_POINTS 1000

extern double x[MAX_POINTS];
extern double y[MAX_POINTS];
extern int num_points;
extern char xlabel[100], ylabel[100]; // holds the label names

void load_csv_data(const char *filename);

#endif
