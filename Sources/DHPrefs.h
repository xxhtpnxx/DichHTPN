#import <Foundation/Foundation.h>

#define DH_DOMAIN @"com.xxhtpnxx.dichhtpn"

/// Đọc cài đặt mới nhất mỗi lần gọi, nên đổi trong Cài đặt là có tác dụng ngay.
@interface DHPrefs : NSObject
+ (NSString *)string:(NSString *)key or:(NSString *)fallback;
+ (void)sync;
@end
