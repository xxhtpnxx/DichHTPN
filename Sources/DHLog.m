#import "DHLog.h"
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

void DHLog(NSString *format, ...) {
    va_list a; va_start(a, format);
    NSString *s = [[NSString alloc] initWithFormat:format arguments:a];
    va_end(a);
    static NSDateFormatter *f; static dispatch_once_t once;
    dispatch_once(&once, ^{ f = [NSDateFormatter new]; f.dateFormat = @"MM-dd HH:mm:ss.SSS"; });
    NSData *d = [[NSString stringWithFormat:@"%@ %@\n", [f stringFromDate:NSDate.date], s] dataUsingEncoding:NSUTF8StringEncoding];
    int fd = open(DH_LOG_PATH.fileSystemRepresentation, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0644);
    if (fd < 0) return;
    struct stat st;
    if (!fstat(fd, &st) && st.st_size > 65536) ftruncate(fd, 0);
    write(fd, d.bytes, d.length); // vào bộ nhớ hệ thống ngay, SpringBoard sập vẫn còn
    close(fd);
}
