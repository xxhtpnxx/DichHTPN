#import <Foundation/Foundation.h>

typedef void (^DHTranslateDone)(NSArray<NSString *> *_Nullable result, NSString *_Nullable error);

@interface DHTranslator : NSObject
/// Kết quả cùng thứ tự và số lượng với texts. completion luôn chạy trên main thread.
+ (void)translate:(NSArray<NSString *> *_Nonnull)texts completion:(DHTranslateDone _Nonnull)completion;
/// Mã ngôn ngữ của t; câu ngắn thì đoán theo cả trang.
+ (NSString *_Nonnull)languageOf:(NSString *_Nonnull)t page:(NSString *_Nonnull)page;
@end
