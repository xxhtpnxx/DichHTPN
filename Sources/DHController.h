#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, DHMode) { DHModeFull = 0, DHModeArea = 1, DHModeLive = 2 };

/// Các nút Control Center gọi vào lớp này (cùng nằm trong SpringBoard).
@interface DHController : NSObject
+ (instancetype)shared;
@property (nonatomic, readonly) BOOL liveOn;
- (void)startMode:(DHMode)mode;
- (void)stop;
@end
