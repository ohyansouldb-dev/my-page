#import <Cocoa/Cocoa.h>
#import "white-cat.h"

static NSImage *menuCat(BOOL reminder) {
    NSImage *image=[NSImage imageWithSize:NSMakeSize(24,20) flipped:YES drawingHandler:^BOOL(NSRect rect){
        [NSGraphicsContext saveGraphicsState];
        NSAffineTransform *scale=[NSAffineTransform transform];
        [scale scaleBy:rect.size.width/56]; [scale concat];
        whiteFace(28,26,reminder);
        [NSGraphicsContext restoreGraphicsState];
        return YES;
    }];
    image.template=NO;
    image.accessibilityDescription=@"白い水飲み猫";
    return image;
}

static const NSTimeInterval hour = 3600;

@interface WaterCat : NSObject <NSApplicationDelegate>
@property(strong) NSStatusItem *cat;
@property(strong) NSPanel *notice;
@property(strong) NSDate *due;
@property(strong) NSTimer *timer;
@end

@implementation WaterCat
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    self.cat = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    NSStatusBarButton *button = self.cat.button;
    button.imagePosition=NSImageLeft;
    button.target = self;
    button.action = @selector(click:);
    [button sendActionOn:NSEventMaskLeftMouseUp | NSEventMaskRightMouseUp];

    NSRect rect = NSMakeRect(0, 0, 178, 48);
    self.notice = [[NSPanel alloc] initWithContentRect:rect
        styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    self.notice.level = NSStatusWindowLevel;
    self.notice.hidesOnDeactivate = NO;
    self.notice.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
        NSWindowCollectionBehaviorFullScreenAuxiliary;
    self.notice.opaque = NO;
    self.notice.backgroundColor = NSColor.clearColor;
    self.notice.hasShadow = YES;
    NSButton *drink = [NSButton buttonWithTitle:@"💧 水を飲もう" target:self action:@selector(reset:)];
    drink.frame = rect;
    drink.bezelStyle = NSBezelStyleRegularSquare;
    drink.font = [NSFont boldSystemFontOfSize:16];
    self.notice.contentView = drink;

    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self
        selector:@selector(check:) name:NSWorkspaceDidWakeNotification object:nil];
    [self reset:nil];
}

- (void)click:(id)sender {
    NSEvent *event = NSApp.currentEvent;
    if (event.type == NSEventTypeRightMouseUp || (event.modifierFlags & NSEventModifierFlagControl)) {
        NSMenu *menu = [[NSMenu alloc] initWithTitle:@"水飲み猫"];
        [menu addItemWithTitle:@"水飲み猫を終了" action:@selector(terminate:) keyEquivalent:@""];
        [NSMenu popUpContextMenu:menu withEvent:event forView:self.cat.button];
    } else {
        [self reset:sender];
    }
}

- (void)reset:(id)sender {
    self.due = [NSDate dateWithTimeIntervalSinceNow:hour];
    [self.notice orderOut:nil];
    self.cat.button.image = menuCat(NO);
    self.cat.button.title = @"";
    NSDateFormatter *format = [NSDateFormatter new];
    format.dateFormat = @"HH:mm:ss";
    self.cat.button.toolTip = [NSString stringWithFormat:@"次は %@ ／ クリックで1時間後に変更、右クリックで終了",
        [format stringFromDate:self.due]];
    [self check:nil];
}

- (void)check:(id)sender {
    [self.timer invalidate];
    NSTimeInterval left = self.due.timeIntervalSinceNow;
    if (left > 0) {
        self.timer = [NSTimer scheduledTimerWithTimeInterval:left target:self
            selector:@selector(check:) userInfo:nil repeats:NO];
        return;
    }
    NSWindow *anchor = self.cat.button.window;
    NSRect area = (anchor.screen ?: NSScreen.mainScreen).visibleFrame;
    CGFloat width = self.notice.frame.size.width;
    CGFloat x = MIN(NSMaxX(area) - width - 8, MAX(NSMinX(area) + 8, NSMidX(anchor.frame) - width / 2));
    [self.notice setFrameTopLeftPoint:NSMakePoint(x, NSMaxY(area) - 6)];
    [self.notice orderFrontRegardless];
    self.cat.button.image = menuCat(YES);
    self.cat.button.title = @"💧";
    self.cat.button.toolTip = @"水を飲もう ／ クリックで次は1時間後";
    // 押さずにいる間も、1時間ごとに知らせる。
    self.due = [NSDate dateWithTimeIntervalSinceNow:hour];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:hour target:self
        selector:@selector(check:) userInfo:nil repeats:NO];
}
@end

int main(void) {
    @autoreleasepool {
        uint32_t count = 0;
        if (CGGetActiveDisplayList(0, NULL, &count) != kCGErrorSuccess || !count ||
            NSScreen.screens.count == 0) {
            fprintf(stderr, "水飲み猫：この実行環境からMacの画面に接続できません。ログイン中のFinderで WaterCat.app を開いてください。\n");
            return 1;
        }
        NSApplication *app = NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        WaterCat * __attribute__((objc_precise_lifetime)) cat = [WaterCat new];
        app.delegate = cat;
        [NSTimer scheduledTimerWithTimeInterval:10 repeats:NO block:^(NSTimer *timer) {
            (void)timer;
            if (!cat.cat.button.window || !cat.timer.valid) {
                fprintf(stderr, "水飲み猫：メニューバーまたはタイマーの初期化に失敗しました。\n");
                exit(1);
            }
        }];
        [app run];
    }
    return 0;
}
