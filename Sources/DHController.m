#import "DHController.h"
#import "DHCapture.h"
#import "DHLive.h"
#import "DHLog.h"
#import "DHOverlay.h"
#import "DHPrefs.h"
#import "DHTranslator.h"
#import <objc/message.h>

@interface NSObject (DHSpringBoard)
+ (id)sharedInstance;
- (BOOL)isVisible;
- (void)dismissAnimated:(BOOL)animated completion:(void (^)(void))completion;
- (UIInterfaceOrientation)activeInterfaceOrientation;
- (id)_accessibilityFrontMostApplication;
- (NSString *)bundleIdentifier;
@end

static void DHLocked(CFNotificationCenterRef c, void *o, CFNotificationName n, const void *obj, CFDictionaryRef info) {
    dispatch_async(dispatch_get_main_queue(), ^{ [DHController.shared stop]; });
}

@implementation DHController {
    DHOverlay *_overlay;
    DHLive *_live;
    NSTimer *_watch;
    NSString *_app;
    UIInterfaceOrientation _orientation;
    NSUInteger _job;
}

+ (instancetype)shared {
    static DHController *c; static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = [self new];
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, DHLocked, CFSTR("com.apple.springboard.lockcomplete"), NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);
    });
    return c;
}

- (BOOL)liveOn { return _live != nil; }

- (void)stop {
    _job++;
    [_watch invalidate]; _watch = nil;
    DHOverlay *o = _overlay; DHLive *l = _live;
    _overlay = nil; _live = nil;
    [o close]; [l stop];
}

- (UIInterfaceOrientation)orientation {
    id app = UIApplication.sharedApplication;
    UIInterfaceOrientation o = [app respondsToSelector:@selector(activeInterfaceOrientation)] ? [app activeInterfaceOrientation] : UIInterfaceOrientationPortrait;
    return o == UIInterfaceOrientationUnknown ? UIInterfaceOrientationPortrait : o;
}

- (NSString *)frontApp {
    id app = UIApplication.sharedApplication;
    if (![app respondsToSelector:@selector(_accessibilityFrontMostApplication)]) return @"";
    id front = [app _accessibilityFrontMostApplication];
    return ([front respondsToSelector:@selector(bundleIdentifier)] ? [front bundleIdentifier] : nil) ?: @"";
}

- (BOOL)blocked:(NSString *)app {
    [DHPrefs sync];
    for (NSString *part in [[DHPrefs string:@"blocked" or:@"bank, momo, zalopay"] componentsSeparatedByString:@","]) {
        NSString *p = [part stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (p.length && [app rangeOfString:p options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    }
    return NO;
}

- (void)startMode:(DHMode)mode {
    [self stop];
    NSUInteger job = _job;
    [self closeControlCenter:^{
        if (job == self->_job) [self begin:mode];
    }];
}

// Phải đợi Control Center đóng hẳn, nếu không ảnh chụp sẽ dính lớp mờ.
- (void)closeControlCenter:(void (^)(void))done {
    Class k = NSClassFromString(@"SBControlCenterController");
    id cc = [k respondsToSelector:@selector(sharedInstance)] ? [k sharedInstance] : nil;
    if ([cc respondsToSelector:@selector(dismissAnimated:completion:)]) [cc dismissAnimated:YES completion:nil];
    [self waitFor:cc tries:20 done:done];
}

- (void)waitFor:(id)cc tries:(int)tries done:(void (^)(void))done {
    BOOL knows = [cc respondsToSelector:@selector(isVisible)];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((knows ? 0.1 : 0.7) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (knows && tries > 0 && [cc isVisible]) { [self waitFor:cc tries:tries - 1 done:done]; return; }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), done);
    });
}

- (void)begin:(DHMode)mode {
    _app = [self frontApp];
    _orientation = [self orientation];
    BOOL blocked = [self blocked:_app];
    DHLog(@"--- 0.2.0 che do %ld huong %ld", (long)mode, (long)_orientation);
    UIImage *shot = [DHCapture imageFor:_orientation region:CGRectNull];
    DHOverlay *overlay = [[DHOverlay alloc] initWithImage:shot orientation:_orientation];
    _overlay = overlay;
    __weak typeof(self) me = self;
    overlay.onClose = ^{ [me overlayClosed]; };
    [self watch];
    if (blocked) { [overlay fail:@"App này nằm trong danh sách không dịch"]; return; }
    if (!shot) { [overlay fail:@"Không chụp được màn hình"]; return; }
    if (mode == DHModeFull) { [self translate:shot offset:CGPointZero card:NO]; return; }

    if (mode == DHModeLive) { [overlay pickRegion:^(CGRect r) { [me live:r]; }]; return; }

    [overlay pickRegionWithTools:^(DHAction action, CGRect r) {
        if (action == DHActionLive) { [me live:r]; return; }
        CGFloat k = shot.scale;
        CGImageRef cut = CGImageCreateWithImageInRect(shot.CGImage, CGRectMake(r.origin.x * k, r.origin.y * k, r.size.width * k, r.size.height * k));
        UIImage *part = cut ? [UIImage imageWithCGImage:cut scale:k orientation:UIImageOrientationUp] : nil;
        CGImageRelease(cut);
        if (!part) { [me retryWith:@"Không cắt được vùng này"]; return; }
        if (action == DHActionCopyImage) [me copyImage:part];
        else if (action == DHActionCopyText) [me copyText:part];
        else [me translate:part offset:r.origin card:YES];
    }];
}

- (void)retryWith:(NSString *)text { [_overlay retry:text]; }

- (void)copyImage:(UIImage *)image {
    UIPasteboard.generalPasteboard.image = image;
    [_overlay finish:@"Đã chép ảnh"];
}

- (void)copyText:(UIImage *)image {
    DHOverlay *overlay = _overlay;
    [overlay status:@"Đang đọc chữ" busy:YES];
    [DHCapture readAll:image completion:^(NSString *text, NSString *error) {
        if (self->_overlay != overlay) return;
        if (!text) { [overlay retry:error]; return; }
        UIPasteboard.generalPasteboard.string = text;
        [overlay finish:@"Đã chép chữ"];
    }];
}

- (void)overlayClosed {
    _overlay = nil;
    if (!_live) { _job++; [_watch invalidate]; _watch = nil; }
}

- (void)translate:(UIImage *)image offset:(CGPoint)offset card:(BOOL)card {
    DHOverlay *overlay = _overlay;
    void (^failed)(NSString *) = ^(NSString *text) { card ? [overlay retry:text] : [overlay fail:text]; };
    BOOL portrait = UIInterfaceOrientationIsPortrait(_orientation);
    [overlay status:@"Đang đọc chữ" busy:YES];
    [DHCapture read:image completion:^(NSArray<DHBlock *> *blocks, NSString *error) {
        if (self->_overlay != overlay) return; // người dùng đã tắt
        if (error) { failed(error); return; }
        if (!card && portrait) // bỏ giờ và tên nhà mạng trên cùng
            blocks = [blocks filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(DHBlock *b, NSDictionary *d) { return CGRectGetMidY(b.frame) > overlay.statusBarHeight; }]];
        if (!blocks.count) { failed(@"Không thấy chữ nước ngoài nào"); return; }
        [overlay status:@"Đang dịch" busy:YES];
        [DHTranslator translate:[blocks valueForKey:@"text"] completion:^(NSArray<NSString *> *r, NSString *err) {
            if (self->_overlay != overlay) return;
            DHLog(@"dich %lu doan: %@", (unsigned long)blocks.count, err ?: @"ok");
            if (!r) { failed(err); return; }
            [blocks enumerateObjectsUsingBlock:^(DHBlock *b, NSUInteger i, BOOL *stop) { b.translation = r[i]; }];
            @try { card ? [overlay showCard:blocks offset:offset] : [overlay show:blocks offset:offset]; DHLog(@"da hien ban dich"); }
            @catch (NSException *e) { DHLog(@"ngoai le khi hien: %@ %@", e.name, e.reason); [overlay fail:@"Lỗi khi hiện bản dịch"]; }
        }];
    }];
}

- (void)live:(CGRect)region {
    DHLive *live = [[DHLive alloc] initWithRegion:region orientation:_orientation];
    _live = live;
    __weak typeof(self) me = self;
    live.onClose = ^{ [me liveClosed]; };
    [_overlay close];
}

- (void)liveClosed { _live = nil; [_watch invalidate]; _watch = nil; }

// Chuyển app hoặc xoay máy thì tự tắt.
- (void)watch {
    __weak typeof(self) weakMe = self;
    [_watch invalidate];
    _watch = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        __strong typeof(weakMe) me = weakMe;
        if (!me) { [t invalidate]; return; }
        if (![[me frontApp] isEqualToString:me->_app] || [me orientation] != me->_orientation) [me stop];
    }];
}
@end
