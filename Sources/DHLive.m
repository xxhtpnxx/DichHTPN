#import "DHLive.h"
#import "DHCapture.h"
#import "DHLayout.h"
#import "DHLog.h"
#import "DHOverlay.h"
#import "DHTranslator.h"

@implementation DHLive {
    CGRect _region, _panelStart;
    UIInterfaceOrientation _orientation;
    DHWindow *_window;
    UILabel *_label;
    NSTimer *_timer;
    NSData *_last, *_done;
    NSString *_text;
    BOOL _busy, _stopped;
    int _waited;
}

- (instancetype)initWithRegion:(CGRect)region orientation:(UIInterfaceOrientation)o {
    if ((self = [super init])) {
        _region = region; _orientation = o;
        CGSize s = [DHCapture sizeFor:o];
        CGFloat w = MIN(s.width - 24, MAX(region.size.width, 260)), h = MIN(110, s.height * 0.3), gap = 8;
        CGFloat x = MAX(12, MIN(CGRectGetMidX(region) - w / 2, s.width - w - 12));
        CGFloat below = CGRectGetMaxY(region) + gap, above = region.origin.y - gap - h;
        CGFloat y = below + h < s.height - 24 ? below : above > 8 ? above : 8;
        CGRect panel = CGRectMake(x, y, w, h);
        _window = [DHWindow make:[DHCapture portraitRect:panel orientation:o] stage:panel.size orientation:o];
        UIView *card = _window.stage;
        card.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.94];
        card.layer.cornerRadius = 16;
        card.clipsToBounds = YES;
        _label = [[UILabel alloc] initWithFrame:CGRectMake(14, 8, w - 62, h - 16)];
        _label.textColor = UIColor.whiteColor;
        _label.font = [UIFont systemFontOfSize:17 weight:UIFontWeightMedium];
        _label.numberOfLines = 0;
        _label.adjustsFontSizeToFitWidth = YES;
        _label.minimumScaleFactor = 0.55;
        _label.text = @"Đang chờ chữ…";
        [card addSubview:_label];
        UIButton *x1 = [UIButton buttonWithType:UIButtonTypeSystem];
        x1.frame = CGRectMake(w - 46, 2, 44, 44);
        x1.tintColor = UIColor.whiteColor;
        x1.accessibilityLabel = @"Tắt dịch trực tiếp";
        [x1 setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
        [x1 addTarget:self action:@selector(stop) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:x1];
        [card addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(drag:)]];
        _window.hidden = NO;
        __weak typeof(self) me = self;
        _timer = [NSTimer scheduledTimerWithTimeInterval:0.8 repeats:YES block:^(NSTimer *t) { [me tick]; }];
        _timer.tolerance = 0.2;
    }
    return self;
}

- (void)stop {
    if (_stopped) return;
    _stopped = YES;
    [_timer invalidate]; _timer = nil;
    _window.hidden = YES; _window.rootViewController = nil; _window = nil;
    if (self.onClose) self.onClose();
}

- (void)drag:(UIPanGestureRecognizer *)g {
    // Tọa độ của cửa sổ luôn dọc theo máy nên phải quy độ dời theo màn hình.
    CGPoint d = [g translationInView:nil];
    if (g.state == UIGestureRecognizerStateBegan) _panelStart = _window.frame;
    CGPoint now = [g locationInView:nil];
    CGPoint screen = [_window convertPoint:now toWindow:nil];
    static CGPoint from;
    if (g.state == UIGestureRecognizerStateBegan) from = CGPointMake(screen.x - d.x, screen.y - d.y);
    CGSize s = DHCapture.portraitSize;
    CGRect f = _panelStart;
    f.origin.x = MAX(0, MIN(f.origin.x + screen.x - from.x, s.width - f.size.width));
    f.origin.y = MAX(0, MIN(f.origin.y + screen.y - from.y, s.height - f.size.height));
    _window.frame = f;
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) {
        // Đè lên vùng đang đọc thì tweak sẽ đọc chính chữ của nó, nên trả về chỗ cũ.
        if (CGRectIntersectsRect(f, [DHCapture portraitRect:_region orientation:_orientation]))
            [UIView animateWithDuration:0.2 animations:^{ self->_window.frame = self->_panelStart; }];
    }
}

- (void)tick {
    if (_busy || _stopped) return;
    UIImage *img = [DHCapture imageFor:_orientation region:_region];
    NSData *sig = img ? [DHCapture signature:img] : nil;
    if (!sig) { _label.text = @"Không chụp được vùng này"; return; }
    BOOL moving = !_last || dh_changed(_last.bytes, sig.bytes, (int)sig.length);
    _last = sig;
    // Đợi chữ chạy xong (hai lần chụp giống nhau) và khác lần đã dịch thì mới đọc.
    // Video phía sau chữ thì hình không bao giờ đứng yên: sau vài nhịp cứ đọc.
    if (moving && ++_waited < 3) return;
    if (_done && !dh_changed(_done.bytes, sig.bytes, (int)sig.length)) return;
    _waited = 0;
    _busy = YES;
    if (!_text) _label.text = @"Đang đọc chữ…";
    __weak typeof(self) me = self;
    [DHCapture read:img completion:^(NSArray<DHBlock *> *blocks, NSString *error) { [me read:blocks error:error signature:sig]; }];
}

- (void)read:(NSArray<DHBlock *> *)blocks error:(NSString *)error signature:(NSData *)sig {
    if (_stopped) return;
    _done = sig;
    if (error) { _label.text = error; _busy = NO; return; }
    NSArray<NSString *> *texts = [blocks valueForKey:@"text"];
    NSString *all = [texts componentsJoinedByString:@"\n"];
    if (!texts.count) { if (!_text) _label.text = @"Chưa thấy chữ nước ngoài trong vùng này"; _busy = NO; return; }
    if ([all isEqualToString:_text]) { _busy = NO; return; }
    if (!_text) _label.text = @"Đang dịch…";
    __weak typeof(self) weakMe = self;
    [DHTranslator translate:texts completion:^(NSArray<NSString *> *r, NSString *err) {
        __strong typeof(weakMe) me = weakMe;
        if (!me || me->_stopped) return;
        DHLog(@"truc tiep dich: %@", err ?: @"ok");
        if (r) { me->_text = all; me->_label.text = [r componentsJoinedByString:@"\n"]; me->_busy = NO; return; }
        me->_label.text = err;
        // Lỗi mạng hoặc hết lượt: nghỉ 5 giây rồi mới thử lại.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ me->_done = nil; me->_busy = NO; });
    }];
}
@end
