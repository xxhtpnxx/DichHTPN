#import <UIKit/UIKit.h>

/// Một nút trong thanh công cụ.
@interface DHTool : NSObject
+ (instancetype)title:(NSString *)title icon:(NSString *)symbol primary:(BOOL)primary action:(void (^)(void))action;
@property (nonatomic, copy, readonly) NSString *title, *icon;
@property (nonatomic, readonly) BOOL primary;
@property (nonatomic, copy, readonly) void (^action)(void);
@end

/// Thanh công cụ nổi: biểu tượng ở trên, tên ở dưới.
@interface DHToolbar : UIView
- (instancetype)initWithTools:(NSArray<DHTool *> *)tools maxWidth:(CGFloat)maxWidth;
@end

/// Bảng kết quả dịch.
@interface DHCard : UIView
- (instancetype)initWithTranslation:(NSString *)translation original:(NSString *)original language:(NSString *)code
                              width:(CGFloat)width maxHeight:(CGFloat)maxHeight;
@property (nonatomic, copy) void (^onClose)(void);
@property (nonatomic, copy) void (^onPlace)(void);
@end
