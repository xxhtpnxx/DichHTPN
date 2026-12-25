// Dùng chung cho ba nút; mỗi file .m chỉ khai báo tên lớp, chế độ và biểu tượng.
#import <ControlCenterUIKit/CCUIToggleModule.h>
#import <UIKit/UIKit.h>
#import "../Sources/DHController.h"

@interface DH_CLASS : CCUIToggleModule
@end

@implementation DH_CLASS
// Tìm lớp lúc chạy để nút không làm hỏng Control Center khi tweak chính bị tắt.
- (DHController *)engine { return [NSClassFromString(@"DHController") shared]; }

- (UIImage *)iconGlyph {
    UIImageSymbolConfiguration *c = [UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightMedium];
    return [[UIImage systemImageNamed:DH_ICON withConfiguration:c] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
- (UIImage *)selectedIconGlyph { return self.iconGlyph; }
- (UIColor *)selectedColor { return UIColor.systemBlueColor; }
- (BOOL)isSelected { return DH_MODE == DHModeLive && self.engine.liveOn; }

- (void)setSelected:(BOOL)selected {
    DHController *e = self.engine;
    if (DH_MODE == DHModeLive && e.liveOn) [e stop];
    else [e startMode:DH_MODE];
    [self refreshState];
}
@end
