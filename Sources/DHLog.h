#import <Foundation/Foundation.h>
#define DH_LOG_PATH @"/var/mobile/Library/Caches/com.xxhtpnxx.dichhtpn.log"
/// Ghi từng bước để biết hỏng ở đâu. Không bao giờ ghi chữ trên màn hình.
void DHLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
