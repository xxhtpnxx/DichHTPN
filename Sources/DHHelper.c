#include "DHHelper.h"
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <spawn.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

extern char **environ;
static pid_t child = 0;
static int to = -1, from = -1;

static int64_t now_ms(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000; }

// Trả về signal đã giết tiến trình con (0 nếu tự thoát).
static int finish(void) {
    int st = 0, sig = 0;
    if (to >= 0) close(to);
    if (from >= 0) close(from);
    to = from = -1;
    if (child > 0) {
        for (int i = 0; i < 20; i++) { // chờ chút để biết nó tự sập vì lý do gì
            pid_t r = waitpid(child, &st, WNOHANG);
            if (r == child) { sig = WIFSIGNALED(st) ? WTERMSIG(st) : 0; child = 0; return sig; }
            if (r < 0 && errno != EINTR) { child = 0; return 0; }
            usleep(10000);
        }
        kill(child, SIGKILL);
        while (waitpid(child, &st, 0) < 0 && errno == EINTR) {}
        child = 0;
    }
    return sig;
}

static int start(const char *path) {
    int in[2], out[2];
    if (pipe(in)) return errno;
    if (pipe(out)) { int e = errno; close(in[0]); close(in[1]); return e; }
    int all[4] = { in[0], in[1], out[0], out[1] };
    for (int i = 0; i < 4; i++) fcntl(all[i], F_SETFD, FD_CLOEXEC);
    posix_spawn_file_actions_t fa; posix_spawnattr_t at;
    posix_spawn_file_actions_init(&fa); posix_spawnattr_init(&at);
    posix_spawn_file_actions_adddup2(&fa, in[0], 0);
    posix_spawn_file_actions_adddup2(&fa, out[1], 1);
    posix_spawn_file_actions_addopen(&fa, 2, "/dev/null", O_WRONLY, 0);
#ifdef POSIX_SPAWN_CLOEXEC_DEFAULT
    posix_spawnattr_setflags(&at, POSIX_SPAWN_CLOEXEC_DEFAULT);
#endif
    char *argv[] = { (char *)path, NULL };
    int e = posix_spawn(&child, path, &fa, &at, argv, environ);
    posix_spawn_file_actions_destroy(&fa); posix_spawnattr_destroy(&at);
    close(in[0]); close(out[1]);
    if (e) { close(in[1]); close(out[0]); child = 0; return e; }
    to = in[1]; from = out[0];
#ifdef F_SETNOSIGPIPE
    fcntl(to, F_SETNOSIGPIPE, 1); // tiến trình con chết thì SpringBoard không bị SIGPIPE kéo theo
#endif
    fcntl(to, F_SETFL, O_NONBLOCK); fcntl(from, F_SETFL, O_NONBLOCK);
    return 0;
}

static int move(int fd, void *buf, size_t n, int writing, int64_t deadline) {
    char *p = buf;
    while (n) {
        int64_t left = deadline - now_ms();
        if (left <= 0) return DH_TIMEOUT;
        struct pollfd f = { fd, writing ? POLLOUT : POLLIN, 0 };
        int r = poll(&f, 1, (int)left);
        if (r < 0 && errno == EINTR) continue;
        if (r < 0) return DH_DIED;
        if (!r) return DH_TIMEOUT;
        ssize_t k = writing ? write(fd, p, n) : read(fd, p, n);
        if (k < 0 && (errno == EAGAIN || errno == EINTR)) continue;
        if (k <= 0) return DH_DIED;
        p += k; n -= (size_t)k;
    }
    return DH_OK;
}

static int once(const DHRequest *req, const void *px, int timeout_s, char **out, size_t *len) {
    int64_t end = now_ms() + timeout_s * 1000LL;
    uint32_t n = 0; int r;
    if ((r = move(to, (void *)req, sizeof *req, 1, end))) return r;
    if ((r = move(to, (void *)px, (size_t)req->width * req->height * 4, 1, end))) return r;
    if ((r = move(from, &n, 4, 0, end))) return r;
    if (!n || n > 8u << 20) return DH_DIED;
    char *b = malloc(n);
    if (!b) return DH_DIED;
    if ((r = move(from, b, n, 0, end))) { free(b); return r; }
    *out = b; *len = n;
    return DH_OK;
}

int dh_helper_call(const char *path, const DHRequest *req, const void *px, int timeout_s, char **out, size_t *len, int *detail) {
    *out = NULL; *len = 0; *detail = 0;
    for (int fresh = 0;;) {
        if (!child) { int e = start(path); if (e) { *detail = e; return DH_NO_SPAWN; } fresh = 1; }
        int r = once(req, px, timeout_s, out, len);
        if (!r) return DH_OK;
        *detail = finish();
        // Tiến trình cũ có thể đã tự thoát vì rảnh lâu: mở lại đúng một lần.
        if (r == DH_DIED && !fresh) continue;
        return r;
    }
}
