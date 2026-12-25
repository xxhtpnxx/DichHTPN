// Nói chuyện với tiến trình đọc chữ qua pipe. Ảnh không ghi ra đĩa.
#pragma once
#include <stddef.h>
#include <stdint.h>

#define DH_MAGIC 0x31484444u
typedef struct { uint32_t magic, width, height, cpu; char lang[16]; } DHRequest; // theo sau là width*height*4 byte RGBX
// Trả lời: uint32_t độ dài, rồi JSON.

enum { DH_OK = 0, DH_NO_SPAWN = 1, DH_DIED = 2, DH_TIMEOUT = 3 };

/// Chỉ gọi từ một hàng đợi tuần tự. detail là errno hoặc số signal. *out phải free().
int dh_helper_call(const char *path, const DHRequest *req, const void *pixels, int timeout_s,
                   char **out, size_t *out_len, int *detail);
