#include "csv_data.h"

#include <gtk/gtk.h>
#include <plplot.h>
#include <stdio.h>
#include <stdlib.h>

// PLplot の描画を行う関数
void plot_data() {
  // plinit();
  plenv(0.0, 13.0, 125000000.0, 127000000.0, 0, 0); // 軸の範囲を設定
  pllab(xlabel, ylabel, "");                        // 軸のラベルを設定
  // plcol0(1); // 色を設定
  plline(num_points, x, y); // データのプロット
  plend();
}

// アプリケーションの終了時に plend を呼び出すためのコールバック関数
void on_app_destroy(GtkWidget *widget, gpointer data) {
  (void)widget;
  (void)data;
  // plend(); // PLplot の終了処理
  gtk_main_quit();
}

int main(void) {
  printf("Hello, world!\n");

  // CSVデータの読み込み
  load_csv_data("sample_data/sample.csv");

  // PLplot の初期化をここで行う
  plsdev("xcairo"); // 外部 Cairo デバイスドライバを使用
  plinit();

  // PLplot を使用してデータをプロット
  plot_data();

  // PLplot の終了処理
  plend();

  return 0;
}
