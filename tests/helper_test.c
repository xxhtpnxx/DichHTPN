// Tự gọi lại chính mình làm tiến trình con giả: trả lời đúng, sập, treo, hoặc tự thoát.
#include "DHHelper.h"
#include <assert.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
static int fake(void) {
    for (;;) {
        DHRequest q; size_t got = 0; char b[65536];
        if (fread(&q, sizeof q, 1, stdin) != 1) return 0;
        size_t n = (size_t)q.width * q.height * 4;
        while (got < n) { size_t k = fread(b, 1, n - got < sizeof b ? n - got : sizeof b, stdin); if (!k) return 1; got += k; }
        if (!strcmp(q.lang, "crash")) { signal(SIGABRT, SIG_DFL); abort(); }
        if (!strcmp(q.lang, "hang")) sleep(60);
        uint32_t len = 2; fwrite(&len, 4, 1, stdout); fwrite("{}", 1, 2, stdout); fflush(stdout);
        if (!strcmp(q.lang, "once")) return 0;
    }
}
int main(int c, char **v) {
    if (getenv("DH_FAKE")) return fake();
    setenv("DH_FAKE", "1", 1);
#ifndef F_SETNOSIGPIPE
    signal(SIGPIPE, SIG_IGN);
#endif
    (void)c; char *out; size_t n; int d;
    char *px = calloc(1290 * 2796, 4);
    DHRequest q = { DH_MAGIC, 1290, 2796, 0, "auto" };
#define CALL(l, t) (strcpy(q.lang, l), dh_helper_call(v[0], &q, px, t, &out, &n, &d))
    for (int i = 0; i < 3; i++) { assert(CALL("auto", 5) == DH_OK && n == 2 && !memcmp(out, "{}", 2)); free(out); }
    assert(CALL("crash", 5) == DH_DIED && d == SIGABRT);
    assert(CALL("once", 5) == DH_OK); free(out); usleep(100000);
    assert(CALL("auto", 5) == DH_OK); free(out);              // con đã tự thoát: phải tự mở lại
    assert(CALL("hang", 1) == DH_TIMEOUT);
    assert(CALL("auto", 5) == DH_OK); free(out);
    assert(CALL("crash", 5) == DH_DIED);
    assert(dh_helper_call("/khong/co", &q, px, 1, &out, &n, &d) == DH_NO_SPAWN && d);
    puts("helper ok");
}
