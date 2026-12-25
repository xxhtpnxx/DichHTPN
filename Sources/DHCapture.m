#import "DHCapture.h"
#import "DHLayout.h"
#import "DHPrefs.h"
#import <Vision/Vision.h>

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

+ (VNRecognizeTextRequest *)request {
    VNRecognizeTextRequest *r = [VNRecognizeTextRequest new];
    r.recognitionLevel = VNRequestTextRecognitionLevelAccurate;
    r.usesLanguageCorrection = YES;
    NSString *lang = [DHPrefs string:@"source" or:@"auto"];
    NSArray *want = [lang isEqualToString:@"auto"] ? @[@"zh-Hans", @"zh-Hant", @"ja-JP", @"ko-KR", @"en-US"]
                  : [lang isEqualToString:@"en-US"] ? @[lang] : @[lang, @"en-US"];
    NSArray *have = [r supportedRecognitionLanguagesAndReturnError:nil] ?: @[];
    NSMutableArray *use = [NSMutableArray array];
    for (NSString *l in want) if ([have containsObject:l]) [use addObject:l];
    if (use.count) r.recognitionLanguages = use;
    if (@available(iOS 16.0, *)) r.automaticallyDetectsLanguage = [lang isEqualToString:@"auto"];
    return r;
}

+ (void)read:(UIImage *)image completion:(void (^)(NSArray<DHBlock *> *, NSString *))completion {
    [DHPrefs sync];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ @autoreleasepool {
        NSError *err = nil;
        VNRecognizeTextRequest *req = [self request];
        BOOL ok = [[[VNImageRequestHandler alloc] initWithCGImage:image.CGImage options:@{}] performRequests:@[req] error:&err];
        if (!ok) { // chip AI không dùng được trong SpringBoard thì chuyển sang CPU
            req = [self request];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
            req.usesCPUOnly = YES;
#pragma clang diagnostic pop
            ok = [[[VNImageRequestHandler alloc] initWithCGImage:image.CGImage options:@{}] performRequests:@[req] error:&err];
        }
        NSArray *blocks = ok ? [self blocksFrom:req.results image:image] : nil;
        NSString *msg = ok ? nil : [@"Không đọc được chữ: " stringByAppendingString:err.localizedDescription ?: @""];
        dispatch_async(dispatch_get_main_queue(), ^{ completion(blocks, msg); });
    } });
}

+ (NSArray<DHBlock *> *)blocksFrom:(NSArray<VNRecognizedTextObservation *> *)results image:(UIImage *)image {
    CGFloat W = image.size.width, H = image.size.height;
    NSMutableArray<NSString *> *texts = [NSMutableArray array];
    NSMutableData *buf = [NSMutableData data];
    // Vision đếm từ dưới lên; sắp từ trên xuống để ghép câu đúng thứ tự.
    for (VNRecognizedTextObservation *o in [results sortedArrayUsingComparator:^NSComparisonResult(VNRecognizedTextObservation *a, VNRecognizedTextObservation *b) {
        return [@(CGRectGetMaxY(b.boundingBox)) compare:@(CGRectGetMaxY(a.boundingBox))]; }]) {
        VNRecognizedText *t = [o topCandidates:1].firstObject;
        if (t.confidence < 0.3 || ![self worthTranslating:t.string]) continue;
        CGRect b = o.boundingBox;
        DHLine l = { b.origin.x * W, (1 - CGRectGetMaxY(b)) * H, b.size.width * W, b.size.height * H, 0 };
        [buf appendBytes:&l length:sizeof l];
        [texts addObject:[t.string stringByReplacingOccurrencesOfString:@"\n" withString:@" "]];
    }
    int n = (int)texts.count;
    DHLine *lines = buf.mutableBytes;
    int groups = dh_group_lines(lines, n);

    CGImageRef cg = image.CGImage;
    size_t pw = CGImageGetWidth(cg), ph = CGImageGetHeight(cg);
    NSMutableData *px = [NSMutableData dataWithLength:pw * ph * 4];
    CGColorSpaceRef rgb = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(px.mutableBytes, pw, ph, 8, pw * 4, rgb, (CGBitmapInfo)kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(rgb);
    if (ctx) { CGContextDrawImage(ctx, CGRectMake(0, 0, pw, ph), cg); CGContextRelease(ctx); }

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
