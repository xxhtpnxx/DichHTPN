// Dịch thử thật trên máy Mac: clang -fobjc-arc -ISources tests/translate_live.m Sources/DHTranslator.m Sources/DHPrefs.m -framework Foundation -framework NaturalLanguage
#import "DHTranslator.h"
int main(void) { @autoreleasepool {
    NSArray *t = @[@"Get All 51 Languages with Pimsleur All Access", @"New Deals. New Year", @"Save 50% + free shipping & returns", @"无线头戴式蓝牙耳机，佩戴舒适", @"旅の人よ、この森は夜になると危険だ。"];
    __block int code = 2;
    [DHTranslator translate:t completion:^(NSArray<NSString *> *r, NSString *error) {
        if (error) printf("LOI: %s\n", error.UTF8String);
        for (NSUInteger i = 0; i < r.count; i++) printf("%s -> %s\n", [t[i] UTF8String], r[i].UTF8String);
        code = r.count == t.count ? 0 : 1;
        CFRunLoopStop(CFRunLoopGetMain());
    }];
    CFRunLoopRunInMode(kCFRunLoopDefaultMode, 90, false);
    return code;
} }
