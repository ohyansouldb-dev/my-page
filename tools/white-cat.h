#import <Cocoa/Cocoa.h>
#define P NSMakePoint
#define R NSMakeRect
static NSColor *rgb(int hex) {
    return [NSColor colorWithSRGBRed:(hex>>16)/255. green:((hex>>8)&255)/255.
                               blue:(hex&255)/255. alpha:1];
}
static const int ink=0x302d33, whiteFur=0xffffff, furLine=0x555766, teal=0x21685c;
static inline void box(NSRect r, double radius, int color) {
    [rgb(color) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius] fill];
}
static inline void oval(double x,double y,double w,double h,int color) {
    [rgb(color) setFill];
    [[NSBezierPath bezierPathWithOvalInRect:R(x-w/2,y-h/2,w,h)] fill];
}
static inline void curve(NSPoint a,NSPoint b,NSPoint c,NSPoint d,double width,int color) {
    NSBezierPath *p=[NSBezierPath bezierPath];
    [p moveToPoint:a]; [p curveToPoint:d controlPoint1:b controlPoint2:c];
    p.lineWidth=width; p.lineCapStyle=NSLineCapStyleRound;
    [rgb(color) setStroke]; [p stroke];
}

static inline void whiteFace(double x,double y,BOOL smiling) {
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *move=[NSAffineTransform transform];
    [move translateXBy:x yBy:y]; [move concat];
    NSBezierPath *face=[NSBezierPath bezierPath];
    [face moveToPoint:P(-22,-4)];
    [face lineToPoint:P(-20,-23)]; [face lineToPoint:P(-8,-15)];
    [face curveToPoint:P(8,-15) controlPoint1:P(-3,-16.5) controlPoint2:P(3,-16.5)];
    [face lineToPoint:P(20,-23)]; [face lineToPoint:P(22,-4)];
    [face curveToPoint:P(0,17) controlPoint1:P(28,10) controlPoint2:P(16,17)];
    [face curveToPoint:P(-22,-4) controlPoint1:P(-16,17) controlPoint2:P(-28,10)];
    [face closePath]; face.lineJoinStyle=NSLineJoinStyleRound; face.lineWidth=2.5;
    [rgb(whiteFur) setFill]; [face fill]; [rgb(furLine) setStroke]; [face stroke];
    for(int k=-1;k<=1;k+=2){
        NSBezierPath *ear=[NSBezierPath bezierPath];
        [ear moveToPoint:P(k*17,-17)]; [ear lineToPoint:P(k*12,-12)];
        [ear lineToPoint:P(k*18,-10)]; [ear closePath]; [rgb(0xf3a6a4) setFill]; [ear fill];
        double u=9*k;
        oval(14*k,5,6,4,0xffcfca);
        if(smiling) curve(P(u-3,0),P(u-1,3),P(u+1,3),P(u+3,0),2.3,ink);
        else oval(u,0,4.6,6,ink);
        curve(P(0,5),P(0,8),P(4*k,9),P(5*k,7),1.8,ink);
        for(int j=0;j<2;j++) curve(P(18*k,4+j*3),P(20*k,4+j*3),
            P(23*k,3+j*5),P(26*k,2+j*7),1.3,furLine);
    }
    oval(0,4,5,3.5,0xb36168);
    [NSGraphicsContext restoreGraphicsState];
}

static inline void cat(double s,double t) {
    double hip=90-20*s, tip=56-14*s+5*sin(t);
    oval(137,110,132+26*s,7,0xd6cdbc);
    // 描画を輪郭と白い毛の2回に分け、手足のつなぎ目をなめらかにする。
    for(int pass=0;pass<2;pass++){
        double d=pass?0:4;
        int fur=pass?whiteFur:furLine;
        curve(P(99,hip),P(65,hip+18),P(53,tip-4),P(75,tip),10+d,fur);
        curve(P(131,94),P(149,105),P(160+30*s,101),P(168+32*s,102),10+d,pass?0xdce3ed:furLine);
        curve(P(100,hip),P(119,hip-11),P(122,90+8*s),P(146,93),33+d,fur);
        oval(101,hip+2,39+d,37+d,fur);
        curve(P(103,hip+2),P(100,103),P(93,101),P(88,104),13+d,fur);
        oval(85,105,17+d,11+d,fur);
        curve(P(129,93),P(140,106),P(149+33*s,105),P(160+33*s,106),11+d,fur);
        oval(161+33*s,106,16+d,10+d,fur);
    }
    curve(P(100,hip+6),P(108,hip+8),P(109,hip+14),P(106,hip+17),2,0xb3baca);
    whiteFace(151+14*s,78+15*s,s>.18);
}
