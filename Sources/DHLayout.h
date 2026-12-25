// Phần tính toán thuần C: không dùng API iOS nên chạy thử được trên máy tính.
#pragma once
#include <stdint.h>

typedef struct { double x, y, w, h; int group; } DHLine;

/// Gộp các dòng OCR thuộc cùng một đoạn. Ghi số nhóm (từ 0) vào line.group, trả về số nhóm.
int dh_group_lines(DHLine *lines, int n);

/// Màu nền (màu hay gặp nhất quanh viền) và màu chữ (khác nền nhất) của một vùng RGBA.
void dh_pick_colors(const uint8_t *rgba, int width, int height, int stride,
                    int x, int y, int w, int h, uint8_t bg[3], uint8_t fg[3]);

/// 1 nếu hai ảnh thu nhỏ (xám, cùng cỡ) khác nhau đủ để coi là chữ đã đổi.
int dh_changed(const uint8_t *a, const uint8_t *b, int n);

/// Kéo khung chọn. grip gồm các bit 1 trái, 2 phải, 4 trên, 8 dưới; 0 là dời cả khung.
void dh_drag_rect(int grip, double W, double H, double min, double dx, double dy, double *x, double *y, double *w, double *h);

/// Đổi khung từ tọa độ "nhìn thẳng" sang tọa độ dọc của máy.
/// orientation theo UIInterfaceOrientation: 1 dọc, 2 ngược, 3 landscapeRight, 4 landscapeLeft.
void dh_to_portrait(int orientation, double W, double H, double *x, double *y, double *w, double *h);
