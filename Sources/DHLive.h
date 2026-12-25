#import <UIKit/UIKit.h>

/// Theo dõi một vùng, chữ đổi thì dịch lại. Bảng dịch nằm cạnh vùng, không đè lên.
@interface DHLive : NSObject
- (instancetype)initWithRegion:(CGRect)region orientation:(UIInterfaceOrientation)orientation;
@property (nonatomic, copy) void (^onClose)(void);
- (void)stop;
@end
