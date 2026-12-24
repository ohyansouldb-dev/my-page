#import <Cocoa/Cocoa.h>
#import <EventKit/EventKit.h>
#import <fcntl.h>
#import <sys/stat.h>
#import <unistd.h>

#import "white-cat.h"

@interface Next : NSObject
@property(copy) NSString *title, *source, *message;
@property(strong) NSDate *start;
@end
@implementation Next
- (void)consider:(NSDate *)date name:(NSString *)name now:(NSDate *)now {
    if (!date || [date compare:now]!=NSOrderedDescending ||
        (_start && [date compare:_start]!=NSOrderedAscending)) return;
    self.start=date;
    self.title=name.length?name:@"名称未設定";
}
- (NSString *)countdown:(NSDate *)now {
    if (!_start) return _message ?: @"次の予定はありません";
    return [NSString stringWithFormat:@"あと %.0f 分",ceil(MAX(0,[_start timeIntervalSinceDate:now])/60)];
}
@end

static NSString *readFile(void) {
    NSURL *dir=NSBundle.mainBundle.bundleURL.URLByDeletingLastPathComponent;
    NSURL *url=[dir URLByAppendingPathComponent:@"yotei.txt"];
    int fd=open(url.fileSystemRepresentation,O_RDONLY|O_NOFOLLOW|O_NONBLOCK);
    if(fd<0) return nil;
    struct stat info;
    if(fstat(fd,&info) || !S_ISREG(info.st_mode)){close(fd);return nil;}
    NSFileHandle *file=[[NSFileHandle alloc] initWithFileDescriptor:fd closeOnDealloc:YES];
    NSData *data=[file readDataToEndOfFileAndReturnError:nil];
    [file closeAndReturnError:nil];
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}
static Next *fromText(NSString *text, NSDate *now) {
    Next *n=[Next new]; n.source=@"yotei.txt";
    if(!text){n.message=@"ファイルを読めません"; return n;}
    NSDateFormatter *fmt=[NSDateFormatter new];
    fmt.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    fmt.timeZone=NSTimeZone.localTimeZone;
    fmt.dateFormat=@"yyyy-MM-dd HH:mm";
    NSCharacterSet *space=NSCharacterSet.whitespaceAndNewlineCharacterSet;
    [text enumerateLinesUsingBlock:^(NSString *raw,BOOL *stop){
        (void)stop;
        NSString *line=[raw stringByTrimmingCharactersInSet:space];
        if (!line.length || [line hasPrefix:@"#"]) return;
        if (line.length>17 && [space characterIsMember:[line characterAtIndex:16]]) {
            NSString *stamp=[line substringToIndex:16];
            NSDate *date=[fmt dateFromString:stamp];
            NSString *name=[[line substringFromIndex:17] stringByTrimmingCharactersInSet:space];
            if (date && [[fmt stringFromDate:date] isEqual:stamp] && name.length) {
                [n consider:date name:name now:now]; return;
            }
        }
        n.message=@"日付と書式を確認";
    }];
    return n;
}

static BOOL allowed(void) {
    return [EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent]==EKAuthorizationStatusFullAccess;
}
static Next *fromCalendar(EKEventStore *store,NSDate *now) {
    if(!allowed()) return nil;
    NSArray *calendars=[store calendarsForEntityType:EKEntityTypeEvent];
    if(!calendars.count) return nil;
    Next *n=[Next new]; n.source=@"カレンダー";
    NSDate *begin=now;
    // 直近を優先して小さな期間から検索する。
    for (NSNumber *days in @[@7,@31,@366,@1461]) {
        NSDate *end=[now dateByAddingTimeInterval:days.doubleValue*86400];
        NSPredicate *query=[store predicateForEventsWithStartDate:begin endDate:end calendars:calendars];
        NSArray *events=[store eventsMatchingPredicate:query];
        if(!events || !allowed()) return nil;
        for(EKEvent *event in events) {
            if(event.status!=EKEventStatusCanceled)
                [n consider:event.startDate name:event.title now:now];
        }
        if(n.start) break;
        begin=end;
    }
    if(!n.start) n.message=@"4年以内の予定なし";
    return n;
}

static void line(NSString *text,NSRect rect,double size,CGFloat weight,int color) {
    NSMutableParagraphStyle *para=[NSMutableParagraphStyle new];
    para.lineBreakMode=NSLineBreakByTruncatingTail;
    [text drawInRect:rect withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:size weight:weight],
        NSForegroundColorAttributeName:rgb(color), NSParagraphStyleAttributeName:para}];
}
static void paint(Next *n, NSDate *now) {
    box(R(0,0,294,92),20,0xfff6e6);
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *a=[NSAffineTransform transform];
    [a translateXBy:-25 yBy:-1]; [a scaleBy:.59]; [a concat];
    cat(0,0);
    [NSGraphicsContext restoreGraphicsState];
    line(n.source,R(101,11,164,17),11,NSFontWeightMedium,0x805c43);
    line(n.title?:@"予定猫",R(100,30,182,23),16,NSFontWeightBold,ink);
    line([n countdown:now],R(100,54,188,30),n.start?20:15,NSFontWeightSemibold,teal);
    line(@"×",R(270,6,20,22),17,NSFontWeightMedium,0x775649);
}
@interface Card : NSView
@property(strong) Next *item;
@end
@implementation Card
- (BOOL)isFlipped {return YES;}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {return YES;}
- (void)mouseDown:(NSEvent *)event {
    NSPoint p=[self convertPoint:event.locationInWindow fromView:nil];
    if(NSPointInRect(p,R(262,0,32,32))) [NSApp terminate:nil];
    else [self.window performWindowDragWithEvent:event];
}
- (void)drawRect:(NSRect)dirty {paint(self.item,NSDate.date);}
@end

@interface Agent : NSObject <NSApplicationDelegate>
@property(strong) NSPanel *panel;
@property(strong) Card *card;
@property(strong) EKEventStore *store;
@property(strong) NSOperationQueue *worker;
@property BOOL busy, pending;
@property NSInteger ticks;
@end
@implementation Agent
- (void)refresh {
    if(self.busy){self.pending=YES;return;}
    self.busy=YES;
    [self.worker addOperationWithBlock:^{
        NSDate *now=NSDate.date;
        Next *n=fromCalendar(self.store,now) ?: fromText(readFile(),now);
        [NSOperationQueue.mainQueue addOperationWithBlock:^{
            self.busy=NO;
            self.card.item=n;
            self.card.toolTip=n.title;
            self.card.needsDisplay=YES;
            if(self.pending){self.pending=NO;[self refresh];}
        }];
    }];
}
- (void)changed:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(),^{ [self refresh]; });
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    NSRect area=NSScreen.mainScreen.visibleFrame;
    NSRect frame=R(NSMaxX(area)-310,NSMaxY(area)-108,294,92);
    self.panel=[[NSPanel alloc] initWithContentRect:frame
        styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    self.panel.level=NSFloatingWindowLevel;
    self.panel.hidesOnDeactivate=NO;
    self.panel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;
    self.panel.opaque=NO; self.panel.backgroundColor=NSColor.clearColor;
    self.panel.hasShadow=YES;
    self.card=[[Card alloc] initWithFrame:R(0,0,294,92)];
    Next *loading=[Next new];
    loading.source=@"カレンダー";
    loading.message=@"予定を確認中…";
    self.card.item=loading;
    self.panel.contentView=self.card;
    [self.panel orderFrontRegardless];
    self.worker=[NSOperationQueue new]; self.worker.maxConcurrentOperationCount=1;
    self.store=[EKEventStore new];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(changed:) name:EKEventStoreChangedNotification object:nil];
    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(changed:) name:NSWorkspaceDidWakeNotification object:nil];
    if([EKEventStore authorizationStatusForEntityType:EKEntityTypeEvent]==EKAuthorizationStatusNotDetermined){
        [self.store requestFullAccessToEventsWithCompletion:^(BOOL granted,NSError *error){
            (void)granted; (void)error;
            [self changed:nil];
        }];
    }
    [self refresh];
    [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *t){
        (void)t;
        Next *n=self.card.item;
        self.card.needsDisplay=YES;
        if((n.start && n.start.timeIntervalSinceNow<=0) || ++self.ticks%([n.source isEqual:@"yotei.txt"]?5:60)==0)
            [self refresh];
    }];
}
@end

static int test(void){
    NSDate *base=[NSDate dateWithTimeIntervalSince1970:1800000000];
    NSDateFormatter *f=[NSDateFormatter new];
    f.locale=[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    f.timeZone=NSTimeZone.localTimeZone; f.dateFormat=@"yyyy-MM-dd HH:mm";
    NSDate *now=[f dateFromString:[f stringFromDate:base]];
    NSString *entries=[NSString stringWithFormat:@"# 見本\n誤記\n%@ 散歩\n%@ 過去\n%@ 猫の先生と 打ち合わせ\n",
        [f stringFromDate:[now dateByAddingTimeInterval:3600]],
        [f stringFromDate:[now dateByAddingTimeInterval:-60]],
        [f stringFromDate:[now dateByAddingTimeInterval:720]]];
    Next *n=fromText(entries,now);
    assert([n.title isEqual:@"猫の先生と 打ち合わせ"]);
    assert([[n countdown:[now dateByAddingTimeInterval:59]] isEqual:@"あと 12 分"]);
    assert([[n countdown:[now dateByAddingTimeInterval:60]] isEqual:@"あと 11 分"]);
    assert([fromText(entries,n.start).title isEqual:@"散歩"]);
    assert(!fromText(@"# sample",now).start && fromText(nil,now).message);
    assert(fromText(@"2028-02-31 12:00 x",now).message);
    assert(readFile()!=nil);
    NSBitmapImageRep *bm=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:588 pixelsHigh:184 bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    NSGraphicsContext *g=[NSGraphicsContext graphicsContextWithBitmapImageRep:bm];
    NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithCGContext:g.CGContext flipped:YES];
    NSAffineTransform *a=[NSAffineTransform transform];
    [a translateXBy:0 yBy:184]; [a scaleXBy:2 yBy:-2]; [a concat];
    paint(n,now);
    NSData *data=[bm representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
    return fwrite(data.bytes,1,data.length,stdout)==data.length?0:1;
}
int main(int argc,char **argv){
    @autoreleasepool {
        if(argc==2 && !strcmp(argv[1],"--test"))return test();
        uint32_t count=0;
        if(CGGetActiveDisplayList(0,NULL,&count)!=kCGErrorSuccess || !count || !NSScreen.screens.count){
            fprintf(stderr,"Finderで YoteiCat.app を開いてください。\n");return 1;
        }
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        Agent * __attribute__((objc_precise_lifetime)) agent=[Agent new];
        app.delegate=agent;
        [app run];
    }
    return 0;
}
