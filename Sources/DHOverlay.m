#import "DHOverlay.h"
#import "DHCapture.h"
#import "DHCard.h"
#import "DHLayout.h"
#import "DHTranslator.h"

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
    CAShapeLayer *_dim, *_corners, *_grid;
    CGRect _region, _from;
    int _grip; // -1: đang vẽ khung mới
    void (^_acted)(DHAction, CGRect);
    UIPanGestureRecognizer *_pan;
    UIView *_bar;
    DHCard *_card;
    NSArray<DHBlock *> *_blocks;
    CGPoint _offset;
    NSMutableArray<UIView *> *_labels;
    NSUInteger _note;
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
    _note++;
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
    [self after:2.8 do:^(DHOverlay *me) { [me close]; }];
}

- (void)after:(double)s do:(void (^)(DHOverlay *me))block {
    __weak typeof(self) weakMe = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(s * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        DHOverlay *me = weakMe;
        if (me && !me->_closed) block(me);
    });
}

// Hiện ngắn rồi tự ẩn, trừ khi đã có thông báo mới hơn.
- (void)flash:(NSString *)text for:(double)s {
    [self status:text busy:NO];
    NSUInteger n = _note;
    [self after:s do:^(DHOverlay *me) { if (me->_note == n) [me status:nil busy:NO]; }];
}

- (void)finish:(NSString *)text {
    if (_closed) return;
    [self status:text busy:NO];
    [self after:1.1 do:^(DHOverlay *me) { [me close]; }];
}

- (void)retry:(NSString *)text {
    if (_closed) return;
    [self flash:text for:3.5];
    [self showTools];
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

- (void)pickRegion:(void (^)(CGRect))done { _picked = [done copy]; [self beginPicking]; }
- (void)pickRegionWithTools:(void (^)(DHAction, CGRect))done { _acted = [done copy]; [self beginPicking]; }

- (void)beginPicking {
    _dim = [CAShapeLayer layer];
    _dim.fillColor = [UIColor colorWithWhite:0 alpha:0.5].CGColor;
    _dim.fillRule = kCAFillRuleEvenOdd;
    [_photo.layer addSublayer:_dim];
    _box = [UIView new];
    _box.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.9].CGColor;
    _box.layer.borderWidth = 1;
    _box.userInteractionEnabled = NO;
    [_photo addSubview:_box];
    _grid = [self stroke:0.5 alpha:0.45];
    _corners = [self stroke:4 alpha:1];
    [self cut:CGRectZero];
    _pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panned:)];
    _pan.maximumNumberOfTouches = 1;
    [_photo addGestureRecognizer:_pan];
    [self status:@"Kéo quanh chỗ cần dịch, chạm để hủy" busy:NO];
}

- (CAShapeLayer *)stroke:(CGFloat)width alpha:(CGFloat)alpha {
    CAShapeLayer *l = [CAShapeLayer layer];
    l.fillColor = nil; l.lineWidth = width; l.lineCap = kCALineCapRound; l.lineJoin = kCALineJoinRound;
    l.strokeColor = [UIColor colorWithWhite:1 alpha:alpha].CGColor;
    [_box.layer addSublayer:l];
    return l;
}

- (void)cut:(CGRect)r {
    _region = r;
    CGFloat w = r.size.width, h = r.size.height, c = MIN(22, MIN(w, h) / 2.5);
    UIBezierPath *p = [UIBezierPath bezierPathWithRect:_photo.bounds];
    [p appendPath:[UIBezierPath bezierPathWithRect:r]];
    UIBezierPath *k = [UIBezierPath bezierPath], *g = [UIBezierPath bezierPath];
    for (int i = 0; i < 4 && w > 0; i++) {
        CGFloat x = i & 1 ? w : 0, y = i & 2 ? h : 0, sx = i & 1 ? -c : c, sy = i & 2 ? -c : c;
        [k moveToPoint:CGPointMake(x + sx, y)]; [k addLineToPoint:CGPointMake(x, y)]; [k addLineToPoint:CGPointMake(x, y + sy)];
    }
    for (int i = 1; i < 3 && w > 0; i++) {
        [g moveToPoint:CGPointMake(w * i / 3, 0)]; [g addLineToPoint:CGPointMake(w * i / 3, h)];
        [g moveToPoint:CGPointMake(0, h * i / 3)]; [g addLineToPoint:CGPointMake(w, h * i / 3)];
    }
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    _dim.path = p.CGPath; _corners.path = k.CGPath; _grid.path = g.CGPath;
    _box.frame = r;
    _box.hidden = w <= 0;
    [CATransaction commit];
}

- (int)gripAt:(CGPoint)p {
    CGRect r = _region;
    if (r.size.width <= 0 || !CGRectContainsPoint(CGRectInset(r, -24, -24), p)) return -1;
    // Vùng bắt mép thu nhỏ theo khung để luôn còn chỗ ở giữa mà dời.
    CGFloat ex = MIN(24, r.size.width / 4), ey = MIN(24, r.size.height / 4);
    int g = 0;
    if (p.x < r.origin.x + ex) g |= 1; else if (p.x > CGRectGetMaxX(r) - ex) g |= 2;
    if (p.y < r.origin.y + ey) g |= 4; else if (p.y > CGRectGetMaxY(r) - ey) g |= 8;
    return g;
}

- (void)panned:(UIPanGestureRecognizer *)g {
    CGPoint p = [g locationInView:_photo], d = [g translationInView:_photo];
    if (g.state == UIGestureRecognizerStateBegan) {
        _start = CGPointMake(p.x - d.x, p.y - d.y); // điểm chạm thật, trước khi iOS nhận ra thao tác kéo
        _grip = [self gripAt:_start];
        _from = _region;
        [self status:nil busy:NO];
        [_bar removeFromSuperview]; _bar = nil;
    }
    CGSize s = _photo.bounds.size;
    CGRect r;
    if (_grip < 0) {
        r = CGRectIntersection(CGRectMake(MIN(p.x, _start.x), MIN(p.y, _start.y), fabs(p.x - _start.x), fabs(p.y - _start.y)), _photo.bounds);
        if (CGRectIsNull(r)) r = CGRectZero;
    } else {
        double x = _from.origin.x, y = _from.origin.y, w = _from.size.width, h = _from.size.height;
        dh_drag_rect(_grip, s.width, s.height, 36, d.x, d.y, &x, &y, &w, &h);
        r = CGRectMake(x, y, w, h);
    }
    [self cut:r];
    if (g.state != UIGestureRecognizerStateEnded && g.state != UIGestureRecognizerStateCancelled) return;
    if (r.size.width < 16 || r.size.height < 12) { [self cut:CGRectZero]; [self status:@"Vùng quá nhỏ, kéo lại nhé" busy:NO]; return; }
    [self cut:CGRectIntegral(r)];
    if (_picked) {
        void (^done)(CGRect) = _picked; _picked = nil;
        [self endPicking];
        done(_region);
    } else [self showTools];
}

- (void)endPicking {
    if (_pan) [_photo removeGestureRecognizer:_pan];
    _pan = nil;
    [_dim removeFromSuperlayer]; [_box removeFromSuperview];
    _dim = nil; _box = nil;
}

- (void)showTools {
    if (_region.size.width <= 0) return;
    __weak typeof(self) weakMe = self;
    DHTool *(^tool)(NSString *, NSString *, BOOL, DHAction) = ^(NSString *t, NSString *icon, BOOL main, DHAction a) {
        return [DHTool title:t icon:icon primary:main action:^{ [weakMe act:a]; }];
    };
    [self bar:@[tool(@"Dịch", @"character.bubble", YES, DHActionTranslate), tool(@"Chép chữ", @"doc.on.doc", NO, DHActionCopyText),
                tool(@"Chép ảnh", @"photo", NO, DHActionCopyImage), tool(@"Trực tiếp", @"captions.bubble", NO, DHActionLive),
                [DHTool title:@"Hủy" icon:@"xmark" primary:NO action:^{ [weakMe close]; }]]];
    CGSize s = _photo.bounds.size, b = _bar.bounds.size;
    CGFloat gap = 14, below = CGRectGetMaxY(_region) + gap, above = _region.origin.y - gap - b.height;
    CGFloat top = MAX(_window.safeAreaInsets.top, 8), y;
    if (below + b.height < s.height - 28) y = below;
    else if (above > top) y = above;
    else y = MIN(CGRectGetMaxY(_region), s.height - 28) - b.height - 10; // khung gần kín màn hình: đặt bên trong
    [self pop:_bar x:MAX(10, MIN(CGRectGetMidX(_region) - b.width / 2, s.width - b.width - 10)) y:y];
    _pan.enabled = YES;
}

- (void)act:(DHAction)a {
    if (!_acted || _closed) return;
    [_bar removeFromSuperview]; _bar = nil;
    _pan.enabled = NO;
    _acted(a, _region);
}

- (void)bar:(NSArray<DHTool *> *)tools {
    [_bar removeFromSuperview];
    _bar = [[DHToolbar alloc] initWithTools:tools maxWidth:_photo.bounds.size.width - 20];
    [_window.stage addSubview:_bar];
}

- (void)pop:(UIView *)v x:(CGFloat)x y:(CGFloat)y {
    CGSize s = v.bounds.size;
    v.frame = CGRectMake(round(x), round(y), s.width, s.height);
    v.alpha = 0;
    if (!UIAccessibilityIsReduceMotionEnabled()) v.transform = CGAffineTransformMakeTranslation(0, 14);
    [UIView animateWithDuration:0.28 delay:0 usingSpringWithDamping:0.86 initialSpringVelocity:0 options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{ v.alpha = 1; v.transform = CGAffineTransformIdentity; } completion:nil];
}

#pragma mark - Bảng kết quả

- (void)showCard:(NSArray<DHBlock *> *)blocks offset:(CGPoint)offset {
    if (_closed) return;
    _blocks = blocks; _offset = offset;
    [self status:nil busy:NO];
    [_bar removeFromSuperview]; _bar = nil;
    [_card removeFromSuperview];
    NSString *original = [[blocks valueForKey:@"text"] componentsJoinedByString:@"\n"];
    NSString *translation = [[blocks valueForKey:@"translation"] componentsJoinedByString:@"\n"];
    CGSize s = _window.stage.bounds.size;
    UIEdgeInsets safe = s.height > s.width ? _window.safeAreaInsets : UIEdgeInsetsMake(10, 0, 10, 0);
    CGFloat w = MIN(s.width - 24, 440), room = s.height - safe.top - MAX(safe.bottom, 12) - 12;
    _card = [[DHCard alloc] initWithTranslation:translation original:original language:[DHTranslator languageOf:original page:original]
                                          width:w maxHeight:MIN(room, MAX(300, s.height * 0.62))];
    __weak typeof(self) weakMe = self;
    _card.onClose = ^{ [weakMe close]; };
    _card.onPlace = ^{ [weakMe place]; };
    [_window.stage addSubview:_card];
    // Đặt ở nửa màn hình không có vùng đang dịch.
    BOOL top = _region.size.width > 0 && CGRectGetMidY(_region) > s.height * 0.55;
    [self pop:_card x:(s.width - w) / 2 y:top ? safe.top + 8 : s.height - MAX(safe.bottom, 12) - _card.bounds.size.height];
}

- (void)place {
    DHCard *c = _card; _card = nil;
    [c removeFromSuperview];
    [self show:_blocks offset:_offset];
}

#pragma mark - Chữ dịch

- (void)show:(NSArray<DHBlock *> *)blocks offset:(CGPoint)offset {
    if (_closed) return;
    _blocks = blocks; _offset = offset;
    [self endPicking];
    for (UIView *v in _labels) [v removeFromSuperview];
    _labels = [NSMutableArray array];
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
        [_labels addObject:l];
    }
    [self status:nil busy:NO];
    __weak typeof(self) weakMe = self;
    [self bar:@[[DHTool title:@"Xem bảng" icon:@"text.alignleft" primary:NO action:^{ [weakMe openCard]; }],
                [DHTool title:@"Chép hết" icon:@"doc.on.doc" primary:YES action:^{ [weakMe copyAll]; }],
                [DHTool title:@"Đóng" icon:@"xmark" primary:NO action:^{ [weakMe close]; }]]];
    CGSize s = _window.stage.bounds.size;
    [self pop:_bar x:(s.width - _bar.bounds.size.width) / 2 y:s.height - MAX(_window.safeAreaInsets.bottom, 12) - _bar.bounds.size.height - 4];
}

- (void)openCard {
    for (UIView *v in _labels) [v removeFromSuperview];
    _labels = nil;
    [self showCard:_blocks offset:_offset];
}

- (void)copyAll {
    UIPasteboard.generalPasteboard.string = [[_blocks valueForKey:@"translation"] componentsJoinedByString:@"\n"];
    [self flash:@"Đã chép toàn bộ bản dịch" for:1.4];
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
    [self flash:l.showingOriginal ? @"Đã chép chữ gốc" : @"Đã chép bản dịch" for:1.2];
}

- (void)tapped:(UITapGestureRecognizer *)g {
    if (_region.size.width > 0 && !_card && !_labels) return; // đang chỉnh khung hoặc đang dịch: đã có nút Hủy
    [self close];
}
@end
