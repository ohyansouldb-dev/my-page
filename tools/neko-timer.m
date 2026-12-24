#import <Cocoa/Cocoa.h>
#import <mach/mach_time.h>

// スリープ中も進み、時計の時刻設定に左右されない秒数。
static double now(void) {
    mach_timebase_info_data_t scale;
    mach_timebase_info(&scale);
    return (double)mach_continuous_time()*scale.numer/scale.denom/1e9;
}

typedef struct { double elapsed, since; BOOL running; } Clock;
typedef struct { BOOL rest; double age, duration; int left; } Phase;
static double elapsed(Clock c, double t) {
    return c.elapsed + (c.running ? t-c.since : 0);
}
static void toggle(Clock *c, double t) {
    c->elapsed = elapsed(*c,t);
    c->since = t;
    c->running = !c->running;
}
static Phase phase(Clock c, double t) {
    double pos = fmod(elapsed(c,t),1800);
    BOOL rest = pos >= 1500;
    double age = rest ? pos-1500 : pos, duration = rest ? 300 : 1500;
    return (Phase){rest,age,duration,(int)ceil(duration-age)};
}

#import "white-cat.h"

static void label(NSString *s,double x,double y,NSFont *font,int color) {
    NSDictionary *a=@{NSFontAttributeName:font,NSForegroundColorAttributeName:rgb(color)};
    NSSize size=[s sizeWithAttributes:a];
    [s drawAtPoint:P(round(x-size.width/2),round(y-size.height/2)) withAttributes:a];
}

@interface TimerPanel : NSPanel @end
@implementation TimerPanel
- (BOOL)canBecomeKeyWindow {return YES;}
@end

@interface TimerView : NSView {
    Clock clockState;
    BOOL folded;
    NSTimer *pulse;
    NSButton *play,*reset,*fold,*quit;
}
@end
@implementation TimerView
- (BOOL)isFlipped {return YES;}
- (BOOL)mouseDownCanMoveWindow {return YES;}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {return YES;}
- (void)mouseDown:(NSEvent *)event {[self.window performWindowDragWithEvent:event];}
- (NSButton *)button:(NSString *)title rect:(NSRect)rect action:(SEL)action {
    NSButton *b=[NSButton buttonWithTitle:title target:self action:action];
    b.bordered=NO; b.frame=rect;
    b.font=[NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];
    b.contentTintColor=rgb(ink);
    [self addSubview:b];
    return b;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])){
        play=[self button:@"開始" rect:R(19,205,139,37) action:@selector(startPause:)];
        reset=[self button:@"リセット" rect:R(166,205,85,37) action:@selector(restart:)];
        fold=[self button:@"−" rect:R(199,5,32,30) action:@selector(resizePanel:)];
        quit=[self button:@"×" rect:R(231,5,32,30) action:@selector(finish:)];
        fold.toolTip=@"畳む"; quit.toolTip=@"終了";
        quit.keyEquivalent=@"q"; quit.keyEquivalentModifierMask=NSEventModifierFlagCommand;
        [self refresh];
    }
    return self;
}
- (void)startPause:(id)sender {toggle(&clockState,now()); [self refresh];}
- (void)restart:(id)sender {clockState=(Clock){0}; [self refresh];}
- (void)finish:(id)sender {[NSApp terminate:nil];}
- (void)resizePanel:(id)sender {
    folded=!folded;
    NSRect r=self.window.frame, area=self.window.screen.visibleFrame;
    double w=folded?193:270, h=folded?48:260;
    double x=MIN(NSMaxX(area)-w,MAX(NSMinX(area),NSMinX(r)));
    double y=MIN(NSMaxY(area)-h,MAX(NSMinY(area),NSMaxY(r)-h));
    [self.window setFrame:R(x,y,w,h) display:NO];
    fold.frame=folded?R(126,9,32,30):R(199,5,32,30);
    quit.frame=folded?R(158,9,32,30):R(231,5,32,30);
    fold.title=folded?@"＋":@"−"; fold.toolTip=folded?@"広げる":@"畳む";
    reset.hidden=play.hidden=folded;
    [self refresh];
}
- (void)refresh {
    Phase p=phase(clockState,now());
    play.title=clockState.running?@"一時停止":clockState.elapsed?@"再開":@"開始";
    self.needsDisplay=YES;
    double interval=p.rest?1./30:.2;
    if(!clockState.running || pulse.timeInterval!=interval){
        [pulse invalidate]; pulse=nil;
        if(clockState.running){
            pulse=[NSTimer timerWithTimeInterval:interval target:self selector:@selector(tick:) userInfo:nil repeats:YES];
            [NSRunLoop.mainRunLoop addTimer:pulse forMode:NSRunLoopCommonModes];
        }
    }
}
- (void)tick:(NSTimer *)timer {[self refresh];}
- (void)drawRect:(NSRect)dirty {
    Phase p=phase(clockState,now());
    box(self.bounds,folded?14:21,p.rest?0xe4f5ea:0xfff4df);
    NSString *time=[NSString stringWithFormat:@"%02d:%02d",p.left/60,p.left%60];
    NSString *mode=p.rest?@"休み":@"作業";
    NSFont *small=[NSFont systemFontOfSize:13 weight:NSFontWeightBold];
    if(folded){
        if(p.rest){
            [NSGraphicsContext saveGraphicsState];
            NSAffineTransform *a=[NSAffineTransform transform];
            [a translateXBy:-10 yBy:1];
            [a scaleBy:.29]; [a concat];
            cat(.5-.5*cos(p.age*M_PI/2.5),p.age*2);
            [NSGraphicsContext restoreGraphicsState];
        } else label(mode,27,24,small,0x94451d);
        label(time,88,24,[NSFont monospacedDigitSystemFontOfSize:22 weight:NSFontWeightSemibold],ink);
        if(!clockState.running) box(R(19,36,16,2),1,ink);
        return;
    }
    label(@"25分 作業  /  5分 休み",88,21,[NSFont systemFontOfSize:12 weight:NSFontWeightMedium],ink);
    double t=p.rest?p.age:0;
    cat(.5-.5*cos(t*M_PI/2.5),t*2);
    label(mode,135,128,small,p.rest?teal:0x94451d);
    label(time,135,158,[NSFont monospacedDigitSystemFontOfSize:43 weight:NSFontWeightSemibold],ink);
    box(R(22,187,226,5),2.5,0xdcd6c7);
    box(R(22,187,226*(1-p.age/p.duration),5),2.5,p.rest?teal:0xdb7737);
    box(play.frame,11,p.rest?0x94dac1:0xffb86e);
    box(reset.frame,11,0xffffff);
}
@end

static int testClock(void){
    Clock c={0};
    assert(phase(c,17).left==1500);
    toggle(&c,10);
    assert(phase(c,1509.9).left==1);
    assert(phase(c,1510).rest && phase(c,1510).left==300);
    toggle(&c,1520);
    assert(phase(c,5000).left==290);
    toggle(&c,5000);
    assert(phase(c,5289.9).left==1);
    assert(!phase(c,5290).rest && phase(c,5290).left==1500);
    assert(phase(c,8590).rest && phase(c,8590).left==300);
    puts("PASS: 25/5, pause, resume, repeats");
    return 0;
}

int main(int argc,const char **argv){
    @autoreleasepool {
        if(argc==2 && !strcmp(argv[1],"--test")) return testClock();
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        TimerPanel *panel=[[TimerPanel alloc] initWithContentRect:R(0,0,270,260)
            styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
            backing:NSBackingStoreBuffered defer:NO];
        panel.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
        panel.level=NSFloatingWindowLevel;
        panel.hidesOnDeactivate=NO;
        panel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;
        panel.opaque=NO; panel.backgroundColor=NSColor.clearColor;
        panel.hasShadow=YES; panel.movableByWindowBackground=YES;
        panel.contentView=[[TimerView alloc] initWithFrame:R(0,0,270,260)];
        [panel center]; [panel orderFrontRegardless];
        [app run];
    }
    return 0;
}
