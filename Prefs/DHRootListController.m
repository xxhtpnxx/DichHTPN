#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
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
        UIAlertController *a = [UIAlertController alertControllerWithTitle:error ? @"Chưa dịch được" : @"Dịch được rồi"
                                                                   message:error ?: [r componentsJoinedByString:@"\n"] preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    }];
}
@end
