#import "DHCapture.h"
#import "DHLayout.h"
#import "DHHelper.h"
#import "DHLog.h"
#import "DHPrefs.h"
#import <rootless.h>

// Hàm riêng của UIKit: trong SpringBoard nó chụp toàn bộ màn hình, gồm cả app đang mở.
extern UIImage *_UICreateScreenUIImage(void) NS_RETURNS_RETAINED;

@implementation DHBlock
@end

@implementation DHCapture

+ (CGSize)portraitSize {
    CGSize s = UIScreen.mainScreen.bounds.size;
    return CGSizeMake(MIN(s.width, s.height), MAX(s.width, s.height));
}

+ (CGSize)sizeFor:(UIInterfaceOrientation)o {
    CGSize s = self.portraitSize;
    return UIInterfaceOrientationIsLandscape(o) ? CGSizeMake(s.height, s.width) : s;
}

+ (CGRect)portraitRect:(CGRect)r orientation:(UIInterfaceOrientation)o {
    CGSize s = self.portraitSize;
    double x = r.origin.x, y = r.origin.y, w = r.size.width, h = r.size.height;
    dh_to_portrait((int)o, s.width, s.height, &x, &y, &w, &h);
    return CGRectMake(x, y, w, h);
}

+ (UIImage *)imageFor:(UIInterfaceOrientation)o region:(CGRect)region {
    UIImage *shot = _UICreateScreenUIImage();
    CGImageRef raw = shot.CGImage;
    if (!raw) return nil;
    CGSize upright = [self sizeFor:o];
    if (CGRectIsNull(region)) region = CGRectMake(0, 0, upright.width, upright.height);
    // Ảnh gốc nằm dọc theo máy; nếu iOS đã xoay sẵn thì không xoay thêm.
    BOOL already = (CGImageGetWidth(raw) > CGImageGetHeight(raw)) == UIInterfaceOrientationIsLandscape(o) && UIInterfaceOrientationIsLandscape(o);
    CGRect crop = already ? region : [self portraitRect:region orientation:o];
    CGFloat scale = CGImageGetWidth(raw) / (already ? upright.width : self.portraitSize.width);
    CGImageRef cut = CGImageCreateWithImageInRect(raw, CGRectIntegral(CGRectMake(crop.origin.x * scale, crop.origin.y * scale, crop.size.width * scale, crop.size.height * scale)));
    if (!cut) return nil;
    UIImageOrientation turn = UIImageOrientationUp;
    if (!already) turn = o == UIInterfaceOrientationLandscapeRight ? UIImageOrientationLeft
                       : o == UIInterfaceOrientationLandscapeLeft ? UIImageOrientationRight
                       : o == UIInterfaceOrientationPortraitUpsideDown ? UIImageOrientationDown : UIImageOrientationUp;
    UIImage *img = [UIImage imageWithCGImage:cut scale:scale orientation:turn];
    CGImageRelease(cut);
    // Vẽ lại một lần để điểm ảnh thật sự nằm thẳng và ảnh không còn giữ bộ nhớ màn hình.
    UIGraphicsImageRendererFormat *f = [UIGraphicsImageRendererFormat new];
    f.scale = scale; f.opaque = YES; f.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
    return [[[UIGraphicsImageRenderer alloc] initWithSize:region.size format:f] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [img drawInRect:CGRectMake(0, 0, region.size.width, region.size.height)];
    }];
}

+ (NSData *)signature:(UIImage *)image {
    NSMutableData *d = [NSMutableData dataWithLength:48 * 48];
    CGColorSpaceRef g = CGColorSpaceCreateDeviceGray();
    CGContextRef c = CGBitmapContextCreate(d.mutableBytes, 48, 48, 8, 48, g, (CGBitmapInfo)kCGImageAlphaNone);
    CGColorSpaceRelease(g);
    if (!c) return nil;
    CGContextSetInterpolationQuality(c, kCGInterpolationMedium);
    CGContextDrawImage(c, CGRectMake(0, 0, 48, 48), image.CGImage);
    CGContextRelease(c);
    return d;
}

#pragma mark - Đọc chữ

+ (BOOL)worthTranslating:(NSString *)t {
    static NSRegularExpression *vi, *letter; static dispatch_once_t once;
    dispatch_once(&once, ^{
        vi = [NSRegularExpression regularExpressionWithPattern:@"[ăđơưạảấầẩẫậắằẳẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]" options:NSRegularExpressionCaseInsensitive error:nil];
        letter = [NSRegularExpression regularExpressionWithPattern:@"\\p{L}" options:0 error:nil];
    });
    NSRange all = NSMakeRange(0, t.length);
    NSUInteger n = [letter numberOfMatchesInString:t options:0 range:all];
    if (!n || [vi firstMatchInString:t options:0 range:all]) return NO; // số, ký hiệu, hoặc đã là tiếng Việt
    unichar c = [t characterAtIndex:0];
    return n > 1 || c > 0x2E7F; // một chữ Hán vẫn có nghĩa, một chữ Latin thì không
}

+ (BOOL)joinsWithoutSpace:(NSString *)t { return t.length && [t characterAtIndex:t.length - 1] >= 0x2E80 && !([t characterAtIndex:t.length - 1] >= 0xAC00 && [t characterAtIndex:t.length - 1] <= 0xD7AF); }

// Điểm ảnh RGBX của ảnh, dùng cho cả đọc chữ lẫn lấy màu.
+ (NSData *)pixels:(CGImageRef)cg {
    size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg);
    NSMutableData *px = [NSMutableData dataWithLength:w * h * 4];
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = w && h ? CGBitmapContextCreate(px.mutableBytes, w, h, 8, w * 4, rgb, (CGBitmapInfo)kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big) : NULL;
    CGColorSpaceRelease(rgb);
    if (!c) return nil;
    CGContextDrawImage(c, CGRectMake(0, 0, w, h), cg);
    CGContextRelease(c);
    return px;
}

+ (NSDictionary *)recognize:(NSData *)px width:(size_t)w height:(size_t)h error:(NSString **)error {
    static BOOL cpu = NO; // đã hỏng một lần với chip AI/GPU thì từ đó chỉ dùng CPU
    NSString *lang = [DHPrefs string:@"source" or:@"auto"], *path = ROOT_PATH_NS(@"/usr/libexec/dichhtpn-ocr");
    for (;;) {
        DHRequest q = { DH_MAGIC, (uint32_t)w, (uint32_t)h, cpu, {0} };
        strlcpy(q.lang, lang.UTF8String, sizeof q.lang);
        char *out; size_t len; int detail;
        CFAbsoluteTime t = CFAbsoluteTimeGetCurrent();
        int r = dh_helper_call(path.fileSystemRepresentation, &q, px.bytes, 30, &out, &len, &detail);
        id json = r == DH_OK ? [NSJSONSerialization JSONObjectWithData:[NSData dataWithBytesNoCopy:out length:len freeWhenDone:YES] options:0 error:nil] : nil;
        NSString *why = [json isKindOfClass:NSDictionary.class] ? json[@"error"] : nil;
        NSArray *lines = [json isKindOfClass:NSDictionary.class] ? json[@"lines"] : nil;
        DHLog(@"doc chu %zux%zu %@ cpu=%d -> r=%d detail=%d dong=%lu %.2fs %@", w, h, lang, cpu, r, detail, (unsigned long)lines.count, CFAbsoluteTimeGetCurrent() - t, why ?: @"");
        if (lines) return json;
        if (r == DH_NO_SPAWN) { *error = [NSString stringWithFormat:@"Không mở được bộ đọc chữ (mã %d)", detail]; return nil; }
        if (cpu) {
            *error = why ? [@"Không đọc được chữ: " stringByAppendingString:why]
                   : r == DH_TIMEOUT ? @"Bộ đọc chữ chạy quá lâu" : [NSString stringWithFormat:@"Bộ đọc chữ bị sập (mã %d)", detail];
            return nil;
        }
        cpu = YES;
    }
}

+ (dispatch_queue_t)queue {
    static dispatch_queue_t queue; static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("com.xxhtpnxx.dichhtpn.ocr", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0)); });
    return queue;
}

+ (void)readAll:(UIImage *)image completion:(void (^)(NSString *, NSString *))completion {
    [DHPrefs sync];
    dispatch_async([self queue], ^{ @autoreleasepool {
        NSString *error = nil, *text = nil;
        @try {
            CGImageRef cg = image.CGImage;
            NSData *px = cg ? [self pixels:cg] : nil;
            NSArray *lines = px ? [self recognize:px width:CGImageGetWidth(cg) height:CGImageGetHeight(cg) error:&error][@"lines"] : nil;
            lines = [lines sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"y" ascending:YES]]];
            text = [[lines valueForKey:@"t"] componentsJoinedByString:@"\n"];
        } @catch (NSException *e) { error = [@"Lỗi khi đọc chữ: " stringByAppendingString:e.name]; }
        if (!text.length && !error) error = @"Không thấy chữ trong vùng này";
        dispatch_async(dispatch_get_main_queue(), ^{ completion(error ? nil : text, error); });
    } });
}

+ (void)read:(UIImage *)image completion:(void (^)(NSArray<DHBlock *> *, NSString *))completion {
    [DHPrefs sync];
    dispatch_async([self queue], ^{ @autoreleasepool {
        NSArray *blocks = nil; NSString *error = nil;
        @try {
            CGImageRef cg = image.CGImage;
            NSData *px = cg ? [self pixels:cg] : nil;
            NSDictionary *res = px ? [self recognize:px width:CGImageGetWidth(cg) height:CGImageGetHeight(cg) error:&error] : nil;
            if (res) blocks = [self blocksFrom:res[@"lines"] image:image pixels:px];
            else if (!error) error = @"Không lấy được ảnh màn hình";
        } @catch (NSException *e) { // để lọt ra ngoài là máy vào Safe Mode
            DHLog(@"ngoai le khi doc: %@ %@", e.name, e.reason);
            blocks = nil; error = [@"Lỗi khi đọc chữ: " stringByAppendingString:e.name];
        }
        DHLog(@"so doan can dich: %lu", (unsigned long)blocks.count);
        dispatch_async(dispatch_get_main_queue(), ^{ completion(blocks, error); });
    } });
}

+ (NSArray<DHBlock *> *)blocksFrom:(NSArray<NSDictionary *> *)results image:(UIImage *)image pixels:(NSData *)px {
    CGFloat W = image.size.width, H = image.size.height;
    NSMutableArray<NSString *> *texts = [NSMutableArray array];
    NSMutableData *buf = [NSMutableData data];
    for (NSDictionary *o in [results sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"y" ascending:YES]]]) {
        NSString *t = o[@"t"];
        if ([o[@"c"] doubleValue] < 0.25 || ![self worthTranslating:t]) continue;
        DHLine l = { [o[@"x"] doubleValue] * W, [o[@"y"] doubleValue] * H, [o[@"w"] doubleValue] * W, [o[@"h"] doubleValue] * H, 0 };
        [buf appendBytes:&l length:sizeof l];
        [texts addObject:[t stringByReplacingOccurrencesOfString:@"\n" withString:@" "]];
    }
    int n = (int)texts.count;
    DHLine *lines = buf.mutableBytes;
    int groups = dh_group_lines(lines, n);

    CGImageRef cg = image.CGImage;
    size_t pw = CGImageGetWidth(cg), ph = CGImageGetHeight(cg);
    NSMutableArray<DHBlock *> *out = [NSMutableArray array];
    for (int g = 0; g < groups; g++) {
        DHBlock *b = [DHBlock new];
        b.frame = CGRectNull;
        NSMutableString *s = [NSMutableString string];
        double height = 0, minX = INFINITY, maxX = -INFINITY; int count = 0;
        for (int i = 0; i < n; i++) if (lines[i].group == g) {
            if (s.length && ![self joinsWithoutSpace:s]) [s appendString:@" "];
            [s appendString:texts[i]];
            b.frame = CGRectUnion(b.frame, CGRectMake(lines[i].x, lines[i].y, lines[i].w, lines[i].h));
            height += lines[i].h; count++;
            minX = MIN(minX, lines[i].x); maxX = MAX(maxX, lines[i].x);
        }
        b.lineHeight = height / count;
        b.centered = count > 1 && maxX - minX > b.lineHeight * 0.8;
        b.text = s;
        CGFloat k = pw / W; uint8_t bg[3], fg[3];
        CGRect r = CGRectInset(b.frame, -2, -2);
        dh_pick_colors(px.bytes, (int)pw, (int)ph, (int)pw * 4, (int)(r.origin.x * k), (int)(r.origin.y * k), (int)(r.size.width * k), (int)(r.size.height * k), bg, fg);
        b.background = [UIColor colorWithRed:bg[0] / 255.0 green:bg[1] / 255.0 blue:bg[2] / 255.0 alpha:1];
        b.foreground = [UIColor colorWithRed:fg[0] / 255.0 green:fg[1] / 255.0 blue:fg[2] / 255.0 alpha:1];
        [out addObject:b];
    }
    return out;
}
@end
