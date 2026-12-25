#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
#import "../Sources/DHLog.h"
#import "../Sources/DHTranslator.h"

@interface DHRootListController : PSListController
@end

@implementation DHRootListController
- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    return _specifiers;
}

- (void)testTranslate {
    [self.view endEditing:YES]; // lưu ô đang gõ trước khi thử
    [DHTranslator translate:@[@"Hello, nice to meet you.", @"早上好"] completion:^(NSArray<NSString *> *r, NSString *error) {
        [self tell:error ? @"Chưa dịch được" : @"Dịch được rồi" message:error ?: [r componentsJoinedByString:@"\n"]];
    }];
}

- (void)copyLog {
    NSString *log = [NSString stringWithContentsOfFile:DH_LOG_PATH encoding:NSUTF8StringEncoding error:nil];
    if (log.length) UIPasteboard.generalPasteboard.string = log;
    [self tell:log.length ? @"Đã chép nhật ký" : @"Chưa có nhật ký" message:log.length ? @"Dán vào tin nhắn để gửi." : @"Bấm một nút dịch trong Control Center trước."];
}

- (void)tell:(NSString *)title message:(NSString *)message {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
@end
