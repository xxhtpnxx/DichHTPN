#include "DHLayout.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

static int root(const int *p, int i) { while (p[i] != i) i = p[i]; return i; }

// b có phải dòng ngay dưới a trong cùng một đoạn không?
static int follows(const DHLine *a, const DHLine *b) {
    double h = fmin(a->h, b->h), H = fmax(a->h, b->h);
    if (h <= 0 || H / h > 1.35) return 0;
    double gap = b->y - (a->y + a->h);
    if (b->y <= a->y || gap < -0.35 * h || gap > 0.6 * h) return 0;
    double overlap = fmin(a->x + a->w, b->x + b->w) - fmax(a->x, b->x);
    if (overlap <= 0) return 0;
    // Căn trái: dòng trên phải gần đầy, nếu không thì đó là hai mục riêng trong một danh sách.
    if (fabs(a->x - b->x) < 0.8 * H) return a->w >= 0.75 * b->w;
    return fabs((a->x + a->w / 2) - (b->x + b->w / 2)) < 0.6 * H; // căn giữa
}

int dh_group_lines(DHLine *l, int n) {
    if (n <= 0) return 0;
    int *p = malloc(sizeof(int) * (size_t)n), *id = malloc(sizeof(int) * (size_t)n), count = 0;
    if (!p || !id) { free(p); free(id); for (int i = 0; i < n; i++) l[i].group = i; return n; }
    for (int i = 0; i < n; i++) { p[i] = i; id[i] = -1; }
    for (int i = 0; i < n; i++)
        for (int j = 0; j < n; j++)
            if (i != j && follows(&l[i], &l[j])) p[root(p, j)] = root(p, i);
    for (int i = 0; i < n; i++) {
        int r = root(p, i);
        if (id[r] < 0) id[r] = count++;
        l[i].group = id[r];
    }
    free(p); free(id);
    return count;
}

static int clampi(int v, int lo, int hi) { return v < lo ? lo : v > hi ? hi : v; }

void dh_pick_colors(const uint8_t *px, int W, int H, int stride, int x, int y, int w, int h,
                    uint8_t bg[3], uint8_t fg[3]) {
    int x0 = clampi(x, 0, W - 1), x1 = clampi(x + w - 1, 0, W - 1);
    int y0 = clampi(y, 0, H - 1), y1 = clampi(y + h - 1, 0, H - 1);
    int hist[4096] = {0};
    long sum[4096][3];
    memset(sum, 0, sizeof sum);
#define ADD(X, Y) do { const uint8_t *c = px + (size_t)(Y) * (size_t)stride + (size_t)(X) * 4; \
        int k = (c[0] >> 4) << 8 | (c[1] >> 4) << 4 | c[2] >> 4; \
        hist[k]++; sum[k][0] += c[0]; sum[k][1] += c[1]; sum[k][2] += c[2]; } while (0)
    for (int i = x0; i <= x1; i++) { ADD(i, y0); ADD(i, y1); }
    for (int j = y0; j <= y1; j++) { ADD(x0, j); ADD(x1, j); }
#undef ADD
    int best = 0;
    for (int k = 1; k < 4096; k++) if (hist[k] > hist[best]) best = k;
    for (int c = 0; c < 3; c++) bg[c] = (uint8_t)(sum[best][c] / hist[best]);

    int step = (x1 - x0) * (y1 - y0) > 40000 ? 2 : 1, far = 0;
#define DIST(c) (abs((c)[0] - bg[0]) + abs((c)[1] - bg[1]) + abs((c)[2] - bg[2]))
    for (int j = y0; j <= y1; j += step) for (int i = x0; i <= x1; i += step) {
        const uint8_t *c = px + (size_t)j * (size_t)stride + (size_t)i * 4;
        int d = DIST(c); if (d > far) far = d;
    }
    long s[3] = {0, 0, 0}, n = 0;
    for (int j = y0; j <= y1; j += step) for (int i = x0; i <= x1; i += step) {
        const uint8_t *c = px + (size_t)j * (size_t)stride + (size_t)i * 4;
        if (DIST(c) * 4 >= far * 3) { s[0] += c[0]; s[1] += c[1]; s[2] += c[2]; n++; }
    }
#undef DIST
    double luma = 0.299 * bg[0] + 0.587 * bg[1] + 0.114 * bg[2];
    for (int c = 0; c < 3; c++) fg[c] = n ? (uint8_t)(s[c] / n) : 0;
    double lf = 0.299 * fg[0] + 0.587 * fg[1] + 0.114 * fg[2];
    if (fabs(lf - luma) < 70) fg[0] = fg[1] = fg[2] = luma > 140 ? 17 : 255; // quá mờ thì dùng đen/trắng
}

int dh_changed(const uint8_t *a, const uint8_t *b, int n) {
    long total = 0; int big = 0;
    for (int i = 0; i < n; i++) { int d = abs(a[i] - b[i]); total += d; if (d > 24) big++; }
    return total > 2L * n || big * 200 > n;
}

void dh_to_portrait(int o, double W, double H, double *x, double *y, double *w, double *h) {
    double a = *x, b = *y, c = *w, d = *h;
    if (o == 3)      { *x = W - b - d; *y = a;         *w = d; *h = c; }
    else if (o == 4) { *x = b;         *y = H - a - c; *w = d; *h = c; }
    else if (o == 2) { *x = W - a - c; *y = H - b - d; }
}

void dh_drag_rect(int g, double W, double H, double min, double dx, double dy, double *x, double *y, double *w, double *h) {
    double l = *x, t = *y, r = l + *w, b = t + *h;
    if (!g) {
        dx = fmax(-l, fmin(dx, W - r)); dy = fmax(-t, fmin(dy, H - b));
        *x = l + dx; *y = t + dy;
        return;
    }
    if (g & 1) l = fmax(0, fmin(l + dx, r - min));
    if (g & 2) r = fmin(W, fmax(r + dx, l + min));
    if (g & 4) t = fmax(0, fmin(t + dy, b - min));
    if (g & 8) b = fmin(H, fmax(b + dy, t + min));
    *x = l; *y = t; *w = r - l; *h = b - t;
}
