#import <UIKit/UIKit.h>

@interface DHBlock : NSObject
@property (nonatomic) CGRect frame;            // point, tọa độ nhìn thẳng
@property (nonatomic) CGFloat lineHeight;
@property (nonatomic) BOOL centered;
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy) NSString *translation;
@property (nonatomic, strong) UIColor *background, *foreground;
@end

@interface DHCapture : NSObject
/// Kích thước màn hình tính theo chiều dọc của máy.
+ (CGSize)portraitSize;
/// Kích thước theo chiều đang nhìn.
+ (CGSize)sizeFor:(UIInterfaceOrientation)orientation;
+ (CGRect)portraitRect:(CGRect)upright orientation:(UIInterfaceOrientation)orientation;
/// Ảnh màn hình đã xoay thẳng. region là CGRectNull nếu lấy cả màn hình. Gọi trên main thread.
+ (UIImage *)imageFor:(UIInterfaceOrientation)orientation region:(CGRect)region;
/// Đọc chữ. completion chạy trên main thread.
+ (void)read:(UIImage *)image completion:(void (^)(NSArray<DHBlock *> *blocks, NSString *error))completion;
/// Đọc mọi dòng chữ, kể cả tiếng Việt và số, để sao chép.
+ (void)readAll:(UIImage *)image completion:(void (^)(NSString *text, NSString *error))completion;
/// Ảnh xám 48x48 để so xem màn hình có đổi không.
+ (NSData *)signature:(UIImage *)image;
@end
