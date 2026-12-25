#import "DHCard.h"
#import <AVFoundation/AVFoundation.h>

static UIColor *DHAccent(void) { return [UIColor colorWithRed:0.16 green:0.47 blue:1 alpha:1]; }

static UIVisualEffectView *DHBackdrop(CGFloat radius) {
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    v.contentView.backgroundColor = [UIColor colorWithWhite:0.07 alpha:0.55]; // chữ vẫn rõ trên nền sáng
    v.layer.cornerRadius = radius;
    v.layer.cornerCurve = kCACornerCurveContinuous;
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor;
    v.clipsToBounds = YES;
    v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    return v;
}

static void DHShadow(UIView *v) {
    v.layer.shadowColor = UIColor.blackColor.CGColor;
    v.layer.shadowOpacity = 0.35;
    v.layer.shadowRadius = 22;
    v.layer.shadowOffset = CGSizeMake(0, 8);
}

static UIButton *DHButton(NSString *title, NSString *icon, CGFloat size, UIColor *fill, NSDirectionalRectEdge edge, void (^action)(void)) {
    UIButtonConfiguration *c = UIButtonConfiguration.filledButtonConfiguration;
    c.baseBackgroundColor = fill;
    c.baseForegroundColor = UIColor.whiteColor;
    c.image = [UIImage systemImageNamed:icon];
    c.imagePlacement = edge;
    c.imagePadding = edge == NSDirectionalRectEdgeTop ? 5 : 7;
    c.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithPointSize:edge == NSDirectionalRectEdgeTop ? 19 : size weight:UIImageSymbolWeightMedium];
    c.contentInsets = NSDirectionalEdgeInsetsMake(6, 4, 6, 4);
    c.background.cornerRadius = 14;
    if (title) c.attributedTitle = [[NSAttributedString alloc] initWithString:title attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:size weight:UIFontWeightSemibold]}];
    UIButton *b = [UIButton buttonWithConfiguration:c primaryAction:[UIAction actionWithHandler:^(UIAction *a) { if (action) action(); }]];
    b.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    b.accessibilityLabel = title;
    return b;
}

@implementation DHTool
+ (instancetype)title:(NSString *)title icon:(NSString *)icon primary:(BOOL)primary action:(void (^)(void))action {
    DHTool *t = [self new];
    t->_title = [title copy]; t->_icon = [icon copy]; t->_primary = primary; t->_action = [action copy];
    return t;
}
@end

@implementation DHToolbar
- (instancetype)initWithTools:(NSArray<DHTool *> *)tools maxWidth:(CGFloat)maxWidth {
    CGFloat pad = 6, item = MIN(74, (maxWidth - pad * 2) / tools.count);
    if ((self = [super initWithFrame:CGRectMake(0, 0, item * tools.count + pad * 2, 70)])) {
        DHShadow(self);
        UIVisualEffectView *back = DHBackdrop(20);
        back.frame = self.bounds;
        [self addSubview:back];
        [tools enumerateObjectsUsingBlock:^(DHTool *t, NSUInteger i, BOOL *stop) {
            UIButton *b = DHButton(t.title, t.icon, 12, t.primary ? DHAccent() : UIColor.clearColor, NSDirectionalRectEdgeTop, t.action);
            b.frame = CGRectMake(pad + item * i, pad, item, 58);
            [back.contentView addSubview:b];
        }];
    }
    return self;
}
@end

@implementation DHCard {
    AVSpeechSynthesizer *_voice;
    NSString *_translation;
}

- (instancetype)initWithTranslation:(NSString *)translation original:(NSString *)original language:(NSString *)code width:(CGFloat)width maxHeight:(CGFloat)maxHeight {
    if ((self = [super initWithFrame:CGRectMake(0, 0, width, 100)])) {
        _translation = [translation copy];
        DHShadow(self);
        UIVisualEffectView *back = DHBackdrop(28);
        back.frame = self.bounds;
        [self addSubview:back];
        UIView *body = back.contentView;
        CGFloat m = 18, inner = width - m * 2, y = 12;
        __weak typeof(self) me = self;

        // Đầu bảng: từ tiếng gì sang tiếng gì
        NSString *lang = [[NSLocale localeWithLocaleIdentifier:@"vi"] localizedStringForLanguageCode:code] ?: @"Tự nhận";
        lang = [[[lang substringToIndex:1] uppercaseString] stringByAppendingString:[lang substringFromIndex:1]];
        UILabel *head = [self label:[lang stringByAppendingString:@"  →  Tiếng Việt"] size:14 weight:UIFontWeightSemibold color:[UIColor colorWithWhite:1 alpha:0.72]];
        head.frame = CGRectMake(m, y, inner - 44, 36);
        [body addSubview:head];
        UIButton *x = DHButton(nil, @"xmark", 14, [UIColor colorWithWhite:1 alpha:0.14], NSDirectionalRectEdgeLeading, ^{ [me finish:me.onClose]; });
        x.accessibilityLabel = @"Đóng";
        x.configuration = ({ UIButtonConfiguration *c = x.configuration; c.cornerStyle = UIButtonConfigurationCornerStyleCapsule; c; });
        x.frame = CGRectMake(width - 12 - 36, y, 36, 36);
        [body addSubview:x];
        y += 44;

        // Nội dung: bản dịch to, bản gốc nhỏ ở dưới
        CGFloat buttons = 50 + 10 + 46 + 16, room = MAX(60, maxHeight - y - buttons - 16);
        UIScrollView *scroll = [UIScrollView new];
        scroll.indicatorStyle = UIScrollViewIndicatorStyleWhite;
        CGFloat big = translation.length > 260 ? 17 : translation.length > 90 ? 19 : 23, cy = 0;
        UILabel *main = [self label:translation size:big weight:UIFontWeightSemibold color:UIColor.whiteColor];
        cy = [self place:main in:scroll at:cy width:inner] + 14;
        UIView *line = [[UIView alloc] initWithFrame:CGRectMake(0, cy, inner, 0.5)];
        line.backgroundColor = [UIColor colorWithWhite:1 alpha:0.2];
        [scroll addSubview:line];
        cy += 12;
        cy = [self place:[self label:@"Bản gốc" size:13 weight:UIFontWeightSemibold color:[UIColor colorWithWhite:1 alpha:0.55]] in:scroll at:cy width:inner] + 3;
        cy = [self place:[self label:original size:15 weight:UIFontWeightRegular color:[UIColor colorWithWhite:1 alpha:0.78]] in:scroll at:cy width:inner];
        CGFloat h = MIN(cy, room);
        scroll.frame = CGRectMake(m, y, inner, h);
        scroll.contentSize = CGSizeMake(inner, cy);
        scroll.scrollEnabled = cy > h;
        [body addSubview:scroll];
        if (cy > h) dispatch_async(dispatch_get_main_queue(), ^{ [scroll flashScrollIndicators]; });
        y += h + 16;

        // Nút
        __block __weak UIButton *w1, *w2;
        UIButton *copy = DHButton(@"Sao chép bản dịch", @"doc.on.doc", 16, DHAccent(), NSDirectionalRectEdgeLeading, ^{ [me copy:translation from:w1]; });
        w1 = copy;
        copy.frame = CGRectMake(m, y, inner, 50);
        [body addSubview:copy];
        y += 60;
        UIColor *soft = [UIColor colorWithWhite:1 alpha:0.13];
        UIButton *copy2 = DHButton(@"Chép gốc", @"doc.text", 14, soft, NSDirectionalRectEdgeLeading, ^{ [me copy:original from:w2]; });
        w2 = copy2;
        NSArray<UIButton *> *row = @[copy2, DHButton(@"Nghe", @"speaker.wave.2", 14, soft, NSDirectionalRectEdgeLeading, ^{ [me speak]; }),
                                     DHButton(@"Đè lên ảnh", @"text.below.photo", 14, soft, NSDirectionalRectEdgeLeading, ^{ [me finish:me.onPlace]; })];
        CGFloat each = (inner - 16) / 3;
        [row enumerateObjectsUsingBlock:^(UIButton *b, NSUInteger i, BOOL *stop) {
            b.frame = CGRectMake(m + (each + 8) * i, y, each, 46);
            [body addSubview:b];
        }];
        y += 46 + 16;
        self.bounds = CGRectMake(0, 0, width, y);
        self.accessibilityViewIsModal = YES;
    }
    return self;
}

- (UILabel *)label:(NSString *)t size:(CGFloat)s weight:(UIFontWeight)w color:(UIColor *)c {
    UILabel *l = [UILabel new];
    l.numberOfLines = 0;
    NSMutableParagraphStyle *p = [NSMutableParagraphStyle new];
    p.lineSpacing = s * 0.1;
    p.paragraphSpacing = s * 0.35; // tách rõ từng đoạn đọc được
    l.attributedText = [[NSAttributedString alloc] initWithString:t ?: @"" attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:s weight:w], NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: p}];
    return l;
}

- (CGFloat)place:(UILabel *)l in:(UIView *)v at:(CGFloat)y width:(CGFloat)w {
    CGFloat h = ceil([l sizeThatFits:CGSizeMake(w, CGFLOAT_MAX)].height);
    l.frame = CGRectMake(0, y, w, h);
    [v addSubview:l];
    return y + h;
}

- (void)copy:(NSString *)text from:(UIButton *)b {
    UIPasteboard.generalPasteboard.string = text;
    [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeSuccess];
    UIButtonConfiguration *old = b.configuration, *c = [old copy];
    if ([c.attributedTitle.string isEqualToString:@"Đã chép"]) return;
    c.image = [UIImage systemImageNamed:@"checkmark"];
    NSMutableAttributedString *t = [c.attributedTitle mutableCopy];
    [t.mutableString setString:@"Đã chép"];
    c.attributedTitle = t;
    b.configuration = c;
    __weak UIButton *w = b;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ w.configuration = old; });
}

- (void)speak { // bấm lần nữa để dừng
    if (_voice.speaking) { [_voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate]; return; }
    if (!_voice) _voice = [AVSpeechSynthesizer new];
    AVSpeechUtterance *u = [AVSpeechUtterance speechUtteranceWithString:_translation];
    u.voice = [AVSpeechSynthesisVoice voiceWithLanguage:@"vi-VN"];
    [_voice speakUtterance:u];
}

- (void)finish:(void (^)(void))then {
    [_voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    if (then) then();
}

- (void)willMoveToWindow:(UIWindow *)w { if (!w) [_voice stopSpeakingAtBoundary:AVSpeechBoundaryImmediate]; }
@end
