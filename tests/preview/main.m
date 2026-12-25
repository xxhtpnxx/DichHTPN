// App nhỏ chạy trong máy ảo iPhone để chụp giao diện thật của tweak. Tham số: tools, card, long, place, land
#import <UIKit/UIKit.h>
#import "DHCapture.h"
#import "DHLayout.h"
#import "DHOverlay.h"

@implementation DHBlock
@end
@implementation DHCapture // bản giả: chỉ phần tính kích thước
+ (CGSize)portraitSize { return UIScreen.mainScreen.bounds.size; }
+ (CGSize)sizeFor:(UIInterfaceOrientation)o { CGSize s = self.portraitSize; return UIInterfaceOrientationIsLandscape(o) ? CGSizeMake(s.height, s.width) : s; }
+ (CGRect)portraitRect:(CGRect)r orientation:(UIInterfaceOrientation)o { return r; }
+ (UIImage *)imageFor:(UIInterfaceOrientation)o region:(CGRect)r { return nil; }
+ (void)read:(UIImage *)i completion:(void (^)(NSArray<DHBlock *> *, NSString *))c {}
+ (void)readAll:(UIImage *)i completion:(void (^)(NSString *, NSString *))c {}
+ (NSData *)signature:(UIImage *)i { return nil; }
@end
@interface DHOverlay (Preview)
- (void)cut:(CGRect)r;
- (void)showTools;
@end

static DHBlock *block(CGRect f, CGFloat line, NSString *t, NSString *v, UIColor *bg, UIColor *fg, BOOL c) {
    DHBlock *b = [DHBlock new]; b.frame = f; b.lineHeight = line; b.text = t; b.translation = v; b.background = bg; b.foreground = fg; b.centered = c; return b;
}
@interface App : UIResponder <UIApplicationDelegate, UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) DHOverlay *overlay;
@end
@implementation App
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [UIViewController new];
    [self.window makeKeyAndVisible];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self go:NSProcessInfo.processInfo.arguments.lastObject]; });
}
- (void)go:(NSString *)m {
    UIInterfaceOrientation o = [m isEqualToString:@"land"] ? UIInterfaceOrientationLandscapeRight : UIInterfaceOrientationPortrait;
    CGSize s = [DHCapture sizeFor:o]; CGFloat W = s.width;
    UIColor *blue = [UIColor colorWithRed:0.16 green:0.25 blue:0.72 alpha:1], *w = UIColor.whiteColor;
    CGFloat top = UIInterfaceOrientationIsLandscape(o) ? 40 : 190;
    NSArray *B = @[block(CGRectMake(16, top - 70, 300, 24), 24, @"Get All 51 Languages with All Access", @"Học tất cả 51 ngôn ngữ với gói All Access", w, blue, NO),
                   block(CGRectMake(70, top + 40, W - 140, 26), 26, @"Get Ahead of Your Goals", @"Đi trước mục tiêu của bạn", blue, w, YES),
                   block(CGRectMake(40, top + 80, W - 80, 96), 44, @"New Deals. New Year", @"Ưu đãi mới. Năm mới", blue, w, YES),
                   block(CGRectMake(70, top + 190, W - 140, 26), 26, @"Save on All Our Bestsellers", @"Tiết kiệm cho mọi sản phẩm bán chạy", blue, w, YES)];
    UIImage *img = [[[UIGraphicsImageRenderer alloc] initWithSize:s] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        [w setFill]; UIRectFill((CGRect){CGPointZero, s}); [blue setFill]; UIRectFill(CGRectMake(0, top, W, 270));
        [[UIColor colorWithRed:0.95 green:0.6 blue:0.3 alpha:1] setFill]; UIRectFill(CGRectMake(0, top + 270, W, 260));
        for (DHBlock *b in B) {
            NSMutableParagraphStyle *p = [NSMutableParagraphStyle new]; p.alignment = b.centered ? NSTextAlignmentCenter : NSTextAlignmentLeft;
            [b.text drawInRect:CGRectInset(b.frame, -20, 0) withAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:b.lineHeight * 0.72 weight:UIFontWeightSemibold], NSForegroundColorAttributeName: b.foreground, NSParagraphStyleAttributeName: p}];
        }
    }];
    self.overlay = [[DHOverlay alloc] initWithImage:img orientation:o];
    if ([m isEqualToString:@"place"]) { [self.overlay show:B offset:CGPointZero]; return; }
    [self.overlay pickRegionWithTools:^(DHAction a, CGRect r) {}];
    [self.overlay status:nil busy:NO];
    [self.overlay cut:CGRectMake(30, top + 30, W - 60, 196)];
    if ([m isEqualToString:@"tools"]) { [self.overlay showTools]; return; }
    NSArray *R = [B subarrayWithRange:NSMakeRange(1, 3)];
    if ([m isEqualToString:@"long"]) { NSMutableArray *x = [NSMutableArray array]; for (int i = 0; i < 6; i++) [x addObjectsFromArray:R]; R = x; }
    [self.overlay showCard:R offset:CGPointZero];
}
@end
int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"App"); } }
