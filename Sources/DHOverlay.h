#import <UIKit/UIKit.h>
@class DHBlock;

@interface DHWindow : UIWindow
+ (instancetype)make:(CGRect)portraitFrame stage:(CGSize)size orientation:(UIInterfaceOrientation)orientation;
@property (nonatomic, strong, readonly) UIView *stage; // nằm thẳng theo chiều đang nhìn
@end

/// Lớp phủ toàn màn: ảnh màn hình đứng yên, khoanh vùng, chữ dịch đè lên.
@interface DHOverlay : NSObject
- (instancetype)initWithImage:(UIImage *)image orientation:(UIInterfaceOrientation)orientation;
@property (nonatomic, copy) void (^onClose)(void);
@property (nonatomic, readonly) CGFloat statusBarHeight;
- (void)pickRegion:(void (^)(CGRect region))done;
- (void)status:(NSString *)text busy:(BOOL)busy;
- (void)show:(NSArray<DHBlock *> *)blocks offset:(CGPoint)offset;
- (void)fail:(NSString *)text;
- (void)close;
@end
