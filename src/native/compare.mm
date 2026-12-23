// A screening proof from actual 4K frames decoded by the Mac.
// Run through editions.py so the file paths and delivery hashes are checked.
#import <Foundation/Foundation.h>
#import <AppKit/AppKit.h>
#import <AVFoundation/AVFoundation.h>
#include <cstdio>
#include <cmath>

static void require(bool ok,NSString *message){
    if(!ok){fprintf(stderr,"%s\n",message.UTF8String);exit(1);}
}
static NSColor *tone(int rgb){
    return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255. green:((rgb>>8)&255)/255. blue:(rgb&255)/255. alpha:1];
}
static void type(NSString *str,double x,double y,NSFont *style,NSColor *ink,double tracking=0,bool right=false){
    NSDictionary *attr=@{NSFontAttributeName:style,NSForegroundColorAttributeName:ink, NSKernAttributeName:@(tracking)};
    NSSize sz=[str sizeWithAttributes:attr];
    [str drawAtPoint:NSMakePoint(x-(right?sz.width:0),y-sz.height*.5) withAttributes:attr];
}
int main(int argc,const char **argv){@autoreleasepool{
    require(argc==5,@"Supply Classic, Signal and Psychedelic movies, then a fresh proof pathname.");
    NSString *target=[NSString stringWithUTF8String:argv[4]];
    require(![[NSFileManager defaultManager] fileExistsAtPath:target],@"Old proof exists.");
    const double t[]={4.28,44.53,58.17,101.37,140.86,178.59,191.61};
    const int rows=sizeof(t)/sizeof(*t);
    const int w=896,h=w*9/16,gap=16,pad=66,left=194;
    const int W=left+w*3+gap*2+pad,H=242+rows*h+(rows-1)*gap+68;
    NSBitmapImageRep *img=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:W pixelsHigh:H bitsPerSample:8
            samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    require(img!=nil,@"No contact sheet context.");
    NSGraphicsContext *graphics=[NSGraphicsContext graphicsContextWithBitmapImageRep:img];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext=graphics;
    CGContextRef ctx=graphics.CGContext;
    CGContextSetInterpolationQuality(ctx,kCGInterpolationHigh);
    NSColor *paper=tone(0x111317),*white=tone(0xf1eee6),*gold=tone(0xf4bd64),*grey=tone(0xb6bdc4);
    [paper setFill];NSRectFill(NSMakeRect(0,0,W,H));
    NSFont *mono=[NSFont monospacedSystemFontOfSize:32 weight:NSFontWeightMedium];
    NSFont *header=[NSFont systemFontOfSize:86 weight:NSFontWeightLight];
    NSFont *label=[NSFont systemFontOfSize:44 weight:NSFontWeightMedium];
    type(@"Voyager",pad-2,H-85,header,white,-1.65);
    type(@"THREE CUTS   /   SAME INSTANT",W-pad,H-95,mono,grey,2.8,true);
    [tone(0x43454a) setFill];NSRectFill(NSMakeRect(pad,H-155,W-2*pad,2));
    NSArray *titles=@[@"Classic",@"Signal",@"Psychedelic"];
    for(int c=0;c<3;c++){@autoreleasepool{
        NSURL *url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1+c]]];
        AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:@{AVURLAssetPreferPreciseDurationAndTimingKey:@YES}];
        AVAssetImageGenerator *grab=[[AVAssetImageGenerator alloc] initWithAsset:asset];
        grab.requestedTimeToleranceBefore=kCMTimeZero;
        grab.requestedTimeToleranceAfter=kCMTimeZero;
        grab.appliesPreferredTrackTransform=YES;
        int x=left+c*(w+gap);
        type(titles[c],x,H-198,label,c==1?gold:white,-.4);
        for(int i=0;i<rows;i++){@autoreleasepool{
            int frame=(int)lround(t[i]*60000./1001.);
            CMTime pts=CMTimeMake(frame*1001,60000),actual=kCMTimeInvalid;
            NSError *err=nil;
            CGImageRef pic=[grab copyCGImageAtTime:pts actualTime:&actual error:&err];
            require(pic!=NULL,err.localizedDescription ?: @"Missing frame.");
            require(CGImageGetWidth(pic)==3840&&CGImageGetHeight(pic)==2160,@"Expected a 4K frame.");
            require(CMTimeCompare(actual,pts)==0,@"Seek missed the requested exposure.");
            int y=H-242-h-i*(h+gap);
            CGContextDrawImage(ctx,CGRectMake(x,y,w,h),pic);
            if(c==0){
                int sec=(int)floor(CMTimeGetSeconds(actual));
                type([NSString stringWithFormat:@"%d:%02d",sec/60,sec%60],pad,y+h-35,mono,grey,0);
            }
            printf("edition=%d shot=%d frame=%d seconds=%.5f\n",c,i,frame,CMTimeGetSeconds(actual));
            fflush(stdout);CGImageRelease(pic);
        }}
    }}
    [NSGraphicsContext restoreGraphicsState];
    NSData *jpeg=[img representationUsingType:NSBitmapImageFileTypeJPEG properties:@{NSImageCompressionFactor:@.96}];
    NSError *failure=nil;
    require([jpeg writeToFile:target options:NSDataWritingWithoutOverwriting error:&failure],failure.localizedDescription ?: @"No proof written.");
    printf("%d x %d, %zu bytes\n",W,H,(size_t)jpeg.length);
}}
