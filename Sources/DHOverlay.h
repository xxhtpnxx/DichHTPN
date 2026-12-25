#import <UIKit/UIKit.h>
@class DHBlock;

typedef NS_ENUM(NSInteger, DHAction) { DHActionTranslate, DHActionCopyText, DHActionCopyImage, DHActionLive };

@interface DHWindow : UIWindow
+ (instancetype)make:(CGRect)portraitFrame stage:(CGSize)size orientation:(UIInterfaceOrientation)orientation;
@property (nonatomic, strong, readonly) UIView *stage; // nằm thẳng theo chiều đang nhìn
@end

/// Lớp phủ toàn màn: ảnh màn hình đứng yên, khoanh vùng, chữ dịch đè lên.
@interface DHOverlay : NSObject
- (instancetype)initWithImage:(UIImage *)image orientation:(UIInterfaceOrientation)orientation;
@property (nonatomic, copy) void (^onClose)(void);
@property (nonatomic, readonly) CGFloat statusBarHeight;
/// Vẽ khung xong là gọi ngay (dùng cho Dịch trực tiếp).
- (void)pickRegion:(void (^)(CGRect region))done;
/// Vẽ khung xong thì hiện thanh công cụ, khung vẫn chỉnh được.
- (void)pickRegionWithTools:(void (^)(DHAction action, CGRect region))done;
/// Báo lỗi rồi trả lại thanh công cụ để thử tiếp.
- (void)retry:(NSString *)text;
/// Báo ngắn rồi tự đóng.
- (void)finish:(NSString *)text;
/// Bảng kết quả với nút sao chép.
- (void)showCard:(NSArray<DHBlock *> *)blocks offset:(CGPoint)offset;
- (void)status:(NSString *)text busy:(BOOL)busy;
- (void)show:(NSArray<DHBlock *> *)blocks offset:(CGPoint)offset;
- (void)fail:(NSString *)text;
- (void)close;
@end
