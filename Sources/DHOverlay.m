#import "DHOverlay.h"
#import "DHCapture.h"

@interface DHRootController : UIViewController
@end
@implementation DHRootController
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskPortrait; }
- (BOOL)shouldAutorotate { return NO; }
@end

@implementation DHWindow
+ (instancetype)make:(CGRect)frame stage:(CGSize)size orientation:(UIInterfaceOrientation)o {
    UIWindowScene *scene = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes)
        if ([s isKindOfClass:UIWindowScene.class] && ((UIWindowScene *)s).screen == UIScreen.mainScreen) {
            if (!scene || s.activationState == UISceneActivationStateForegroundActive) scene = (UIWindowScene *)s;
        }
    DHWindow *w = scene ? [[self alloc] initWithWindowScene:scene] : [[self alloc] initWithFrame:frame];
    w.rootViewController = [DHRootController new];
    w.frame = frame;
    w.windowLevel = UIWindowLevelStatusBar + 100;
    w.backgroundColor = UIColor.clearColor;
    UIView *stage = [[UIView alloc] initWithFrame:CGRectMake(0, 0, size.width, size.height)];
    CGFloat angle = o == UIInterfaceOrientationLandscapeRight ? M_PI_2 : o == UIInterfaceOrientationLandscapeLeft ? -M_PI_2
                  : o == UIInterfaceOrientationPortraitUpsideDown ? M_PI : 0;
    stage.transform = CGAffineTransformMakeRotation(angle);
    stage.center = CGPointMake(frame.size.width / 2, frame.size.height / 2);
    [w.rootViewController.view addSubview:stage];
    w->_stage = stage;
    return w;
}
// Không giành bàn phím hay trạng thái của app bên dưới.
- (BOOL)_canBecomeKeyWindow { return NO; }
- (BOOL)canBecomeKeyWindow { return NO; }
@end

@interface DHLabel : UILabel
@property (nonatomic) BOOL showingOriginal;
@end
@implementation DHLabel
@end

@implementation DHOverlay {
    DHWindow *_window;
    UIImageView *_photo;
    UILabel *_pill;
    UIActivityIndicatorView *_spin;
    UIView *_box;
    CAShapeLayer *_dim;
    CGPoint _start;
    void (^_picked)(CGRect);
    BOOL _closed;
}

- (instancetype)initWithImage:(UIImage *)image orientation:(UIInterfaceOrientation)o {
    if ((self = [super init])) {
        CGSize p = DHCapture.portraitSize, s = [DHCapture sizeFor:o];
        _window = [DHWindow make:CGRectMake(0, 0, p.width, p.height) stage:s orientation:o];
        _photo = [[UIImageView alloc] initWithFrame:_window.stage.bounds];
        _photo.image = image;
        _photo.userInteractionEnabled = YES;
        [_window.stage addSubview:_photo];
        [_photo addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped:)]];

        _pill = [UILabel new];
        _pill.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        _pill.textColor = UIColor.whiteColor;
        _pill.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.94];
        _pill.textAlignment = NSTextAlignmentCenter;
        _pill.numberOfLines = 0;
        _pill.layer.cornerRadius = 16;
        _pill.clipsToBounds = YES;
        _pill.hidden = YES;
        _spin = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
        _spin.color = UIColor.whiteColor;
        [_pill addSubview:_spin];
        [_window.stage addSubview:_pill];
        _window.hidden = NO;
    }
    return self;
}

- (void)status:(NSString *)text busy:(BOOL)busy {
    _pill.hidden = !text;
    if (!text) return;
    CGSize all = _window.stage.bounds.size;
    _pill.text = busy ? [@"      " stringByAppendingString:text] : text;
    CGSize t = [_pill sizeThatFits:CGSizeMake(MIN(all.width - 72, 360), CGFLOAT_MAX)];
    CGFloat w = MIN(t.width, all.width - 72) + 32, h = t.height + 20;
    _pill.frame = CGRectMake((all.width - w) / 2, all.height > all.width ? 66 : 16, w, h);
    _spin.center = CGPointMake(26, h / 2);
    busy ? [_spin startAnimating] : [_spin stopAnimating];
}

- (CGFloat)statusBarHeight { return MAX(_window.safeAreaInsets.top, 20); }

- (void)fail:(NSString *)text {
    if (_closed) return;
    [self status:text busy:NO];
    __weak typeof(self) me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [me close]; });
}

- (void)close {
    if (_closed) return;
    _closed = YES;
    _window.hidden = YES;
    _window.rootViewController = nil;
    _window = nil;
    if (self.onClose) self.onClose();
}

#pragma mark - Khoanh vùng

- (void)pickRegion:(void (^)(CGRect))done {
    _picked = [done copy];
    _dim = [CAShapeLayer layer];
    _dim.fillColor = [UIColor colorWithWhite:0 alpha:0.5].CGColor;
    _dim.fillRule = kCAFillRuleEvenOdd;
    [_photo.layer addSublayer:_dim];
    _box = [UIView new];
    _box.layer.borderColor = UIColor.whiteColor.CGColor;
    _box.layer.borderWidth = 2.5;
    _box.userInteractionEnabled = NO;
    [_photo addSubview:_box];
    [self cut:CGRectZero];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panned:)];
    pan.maximumNumberOfTouches = 1;
    [_photo addGestureRecognizer:pan];
    [self status:@"Kéo quanh chỗ cần dịch, chạm để hủy" busy:NO];
}

- (void)cut:(CGRect)r {
    UIBezierPath *p = [UIBezierPath bezierPathWithRect:_photo.bounds];
    [p appendPath:[UIBezierPath bezierPathWithRect:r]];
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    _dim.path = p.CGPath;
    [CATransaction commit];
    _box.frame = r;
}

- (void)panned:(UIPanGestureRecognizer *)g {
    CGPoint p = [g locationInView:_photo];
    if (g.state == UIGestureRecognizerStateBegan) {
        CGPoint d = [g translationInView:_photo];
        _start = CGPointMake(p.x - d.x, p.y - d.y); // điểm chạm thật, trước khi iOS nhận ra thao tác kéo
        [self status:nil busy:NO];
    }
    CGRect r = CGRectIntersection(CGRectMake(MIN(p.x, _start.x), MIN(p.y, _start.y), fabs(p.x - _start.x), fabs(p.y - _start.y)), _photo.bounds);
    if (CGRectIsNull(r)) r = CGRectZero;
    [self cut:r];
    if (g.state == UIGestureRecognizerStateCancelled || g.state == UIGestureRecognizerStateFailed) { [self close]; return; }
    if (g.state != UIGestureRecognizerStateEnded) return;
    if (r.size.width < 16 || r.size.height < 12) { [self cut:CGRectZero]; [self status:@"Vùng quá nhỏ, kéo lại nhé" busy:NO]; return; }
    [_photo removeGestureRecognizer:g];
    [_dim removeFromSuperlayer]; [_box removeFromSuperview];
    void (^done)(CGRect) = _picked; _picked = nil;
    if (done) done(CGRectIntegral(r));
}

#pragma mark - Chữ dịch

- (void)show:(NSArray<DHBlock *> *)blocks offset:(CGPoint)offset {
    if (_closed) return;
    CGFloat right = _photo.bounds.size.width - 6;
    for (DHBlock *b in blocks) {
        CGRect r = CGRectInset(CGRectOffset(b.frame, offset.x, offset.y), -3, -2);
        // Tiếng Việt thường dài hơn: nới sang phải nếu bên cạnh còn trống.
        if (!b.centered) {
            CGFloat limit = MIN(right, CGRectGetMaxX(r) + r.size.width * 0.8);
            for (DHBlock *o in blocks) {
                CGRect q = CGRectOffset(o.frame, offset.x, offset.y);
                if (o != b && CGRectGetMinX(q) >= CGRectGetMaxX(r) - 3 && CGRectGetMaxY(q) > r.origin.y && q.origin.y < CGRectGetMaxY(r)) limit = MIN(limit, CGRectGetMinX(q) - 5);
            }
            CGFloat need = [b.translation sizeWithAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:b.lineHeight * 0.78 weight:UIFontWeightMedium]}].width + 8;
            if (need > r.size.width) r.size.width = MAX(r.size.width, MIN(limit - r.origin.x, need));
        }
        DHLabel *l = [[DHLabel alloc] initWithFrame:r];
        l.text = b.translation;
        l.accessibilityHint = b.text;
        l.textColor = b.foreground;
        l.backgroundColor = b.background;
        l.textAlignment = b.centered ? NSTextAlignmentCenter : NSTextAlignmentLeft;
        l.numberOfLines = 0;
        l.layer.cornerRadius = 3;
        l.clipsToBounds = YES;
        CGFloat size = MIN(b.lineHeight * 0.78, 40);
        for (; size > 7; size -= 0.5) {
            CGRect fit = [b.translation boundingRectWithSize:CGSizeMake(r.size.width - 2, CGFLOAT_MAX) options:NSStringDrawingUsesLineFragmentOrigin
                                                  attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:size weight:UIFontWeightMedium]} context:nil];
            if (fit.size.height <= r.size.height + 2) break;
        }
        l.font = [UIFont systemFontOfSize:size weight:UIFontWeightMedium];
        l.userInteractionEnabled = YES;
        [l addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(flip:)]];
        [l addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(copyText:)]];
        [_photo addSubview:l];
    }
    [self status:nil busy:NO];
}

- (void)flip:(UITapGestureRecognizer *)g { // làm trong suốt để thấy chữ gốc bên dưới
    DHLabel *l = (DHLabel *)g.view;
    l.showingOriginal = !l.showingOriginal;
    l.layer.opacity = l.showingOriginal ? 0.02 : 1;
}

- (void)copyText:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    DHLabel *l = (DHLabel *)g.view;
    UIPasteboard.generalPasteboard.string = l.showingOriginal ? l.accessibilityHint : l.text;
    [self status:l.showingOriginal ? @"Đã chép chữ gốc" : @"Đã chép bản dịch" busy:NO];
    __weak typeof(self) me = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [me status:nil busy:NO]; });
}

- (void)tapped:(UITapGestureRecognizer *)g { [self close]; }
@end
