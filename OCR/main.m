// Tiến trình đọc chữ. Chạy riêng để Vision có hỏng cũng không kéo SpringBoard vào Safe Mode.
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <IOSurface/IOSurfaceRef.h>
#import <Vision/Vision.h>
#include <poll.h>
#include <unistd.h>
#include "../Sources/DHHelper.h"

static BOOL readAll(void *buf, size_t n) {
    char *p = buf;
    while (n) { ssize_t k = read(0, p, n); if (k <= 0) return NO; p += k; n -= (size_t)k; }
    return YES;
}
static BOOL writeAll(const void *buf, size_t n) {
    const char *p = buf;
    while (n) { ssize_t k = write(1, p, n); if (k <= 0) return NO; p += k; n -= (size_t)k; }
    return YES;
}

// Ghi kèm vào lỗi để biết tiến trình này có được cấp bộ nhớ ảnh hay không.
static NSString *surfaceState(void) {
    IOSurfaceRef s = IOSurfaceCreate((__bridge CFDictionaryRef)@{(id)kIOSurfaceWidth: @64, (id)kIOSurfaceHeight: @64, (id)kIOSurfaceBytesPerElement: @4});
    if (!s) return @"IOSurface bị chặn";
    CFRelease(s);
    return @"IOSurface ok";
}

static id recognize(CGImageRef image, NSString *lang, BOOL cpu) {
    VNRecognizeTextRequest *r = [VNRecognizeTextRequest new];
    r.recognitionLevel = VNRequestTextRecognitionLevelAccurate;
    r.usesLanguageCorrection = YES;
    BOOL detect = [lang isEqualToString:@"auto"];
    NSArray *want = detect ? @[@"zh-Hans", @"zh-Hant", @"ja-JP", @"ko-KR", @"en-US"] : [lang isEqualToString:@"en-US"] ? @[lang] : @[lang, @"en-US"];
    NSArray *have = [r supportedRecognitionLanguagesAndReturnError:nil] ?: @[];
    NSMutableArray *use = [NSMutableArray array];
    for (NSString *l in want) if ([have containsObject:l]) [use addObject:l];
    if (use.count) r.recognitionLanguages = use;
    if (@available(iOS 16.0, *)) r.automaticallyDetectsLanguage = detect;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    r.usesCPUOnly = cpu;
#pragma clang diagnostic pop
    NSError *err = nil;
    if (![[[VNImageRequestHandler alloc] initWithCGImage:image options:@{}] performRequests:@[r] error:&err])
        return @{@"error": [NSString stringWithFormat:@"%@ [%@]", err.localizedDescription ?: @"Vision lỗi", surfaceState()]};
    NSMutableArray *lines = [NSMutableArray array];
    for (VNRecognizedTextObservation *o in r.results) {
        VNRecognizedText *t = [o topCandidates:1].firstObject;
        CGRect b = o.boundingBox;
        if (t.string) [lines addObject:@{@"t": t.string, @"c": @(t.confidence), @"x": @(b.origin.x), @"y": @(1 - CGRectGetMaxY(b)), @"w": @(b.size.width), @"h": @(b.size.height)}];
    }
    return @{@"lines": lines};
}

int main(void) {
    for (;;) @autoreleasepool {
        struct pollfd f = { 0, POLLIN, 0 };
        if (poll(&f, 1, 120000) <= 0) return 0; // rảnh 2 phút thì tự thoát
        DHRequest q;
        if (!readAll(&q, sizeof q)) return 0;
        if (q.magic != DH_MAGIC || !q.width || !q.height || q.width > 8192 || q.height > 8192) return 2;
        q.lang[sizeof q.lang - 1] = 0;
        NSMutableData *px = [NSMutableData dataWithLength:(size_t)q.width * q.height * 4];
        if (!px || !readAll(px.mutableBytes, px.length)) return 3;
        CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
        CGContextRef c = CGBitmapContextCreate(px.mutableBytes, q.width, q.height, 8, (size_t)q.width * 4, rgb, (CGBitmapInfo)kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
        CGImageRef img = c ? CGBitmapContextCreateImage(c) : NULL;
        id result = nil;
        @try { result = img ? recognize(img, @(q.lang), q.cpu) : @{@"error": @"Không tạo được ảnh"}; }
        @catch (NSException *e) { result = @{@"error": [NSString stringWithFormat:@"%@: %@", e.name, e.reason]}; }
        CGImageRelease(img); CGContextRelease(c); CGColorSpaceRelease(rgb);
        NSData *json = [NSJSONSerialization dataWithJSONObject:result options:0 error:nil];
        uint32_t n = (uint32_t)json.length;
        if (!writeAll(&n, 4) || !writeAll(json.bytes, n)) return 0;
    }
}
