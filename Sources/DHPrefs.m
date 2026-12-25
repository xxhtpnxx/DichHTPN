#import "DHPrefs.h"

@implementation DHPrefs
+ (void)sync { CFPreferencesAppSynchronize((__bridge CFStringRef)DH_DOMAIN); }

+ (NSString *)string:(NSString *)key or:(NSString *)fallback {
    id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)DH_DOMAIN));
    if (![v isKindOfClass:NSString.class]) return fallback;
    NSString *s = [v stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return s.length ? s : fallback;
}
@end
