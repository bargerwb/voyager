// Headless, silent *real time* test, including a seek into the turnover at 28 s.
// AVAssetReader is checked separately for all source frames and PTS values.
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreVideo/CoreVideo.h>
#include <cstdio>
#include <cmath>
#include <algorithm>
static void stop(NSString *why){
    fprintf(stderr,"%s\n",why.UTF8String);
    exit(2);
}
static void tick(){
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.0025]];
}
static uint64_t signature(CVPixelBufferRef x,int& peak){
    if (CVPixelBufferLockBaseAddress(x,kCVPixelBufferLock_ReadOnly)!=kCVReturnSuccess)stop(@"Bad pixel lock");
    auto bytes=(unsigned char *)CVPixelBufferGetBaseAddressOfPlane(x,0);
    auto stride=CVPixelBufferGetBytesPerRowOfPlane(x,0);
    auto w=CVPixelBufferGetWidthOfPlane(x,0),h=CVPixelBufferGetHeightOfPlane(x,0);
    auto bpp=CVPixelBufferGetPixelFormatType(x)==kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange?2:1;
    uint64_t fingerprint=1469598103934665603ULL;
    for(int y=0;y<22;y++)for(int x=0;x<44;x++){
        auto loc=stride*(h*(2*y+1)/44)+(w*(2*x+1)/88)*bpp+bpp-1;
        peak=std::max(peak,(int)bytes[loc]);
        fingerprint^=bytes[loc];
        fingerprint*=1099511628211ULL;
    }
    CVPixelBufferUnlockBaseAddress(x,kCVPixelBufferLock_ReadOnly);
    return fingerprint;
}
int main(int argc,const char **argv){@autoreleasepool{
    if(argc!=4)stop(@"Expected a movie, start and stop time in seconds.");
    auto url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]];
    double first=atof(argv[2]),end=atof(argv[3]);
    if(end<first+2.)stop(@"Select a real test interval.");
    AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:@{AVURLAssetPreferPreciseDurationAndTimingKey:@YES}];
    AVAssetTrack *track=[asset tracksWithMediaType:AVMediaTypeVideo].firstObject;
    bool hd=track.naturalSize.width==1920;
    OSType fmt=hd?kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange:kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange;
    AVPlayerItem *item=[AVPlayerItem playerItemWithAsset:asset];
    AVPlayerItemVideoOutput *out=[[AVPlayerItemVideoOutput alloc] initWithPixelBufferAttributes:@{(id)kCVPixelBufferPixelFormatTypeKey:@(fmt)}];
    out.suppressesPlayerRendering=YES;
    [item addOutput:out];
    AVPlayer *player=[AVPlayer playerWithPlayerItem:item];
    player.muted=YES; player.volume=0;
    double requested=CACurrentMediaTime();
    while(item.status==AVPlayerItemStatusUnknown&&CACurrentMediaTime()-requested<15.)tick();
    if(item.status!=AVPlayerItemStatusReadyToPlay)stop(item.error.localizedDescription ?: @"Player unavailable.");
    __block bool ok=false;
    CMTime start=CMTimeMakeWithSeconds(first,60000);
    [player seekToTime:start toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL done){ok=done;}];
    while(!ok&&CACurrentMediaTime()-requested<27.)tick();
    if(!ok)stop(@"Seek did not finish.");
    __block int stalled=0;
    id listener=[[NSNotificationCenter defaultCenter] addObserverForName:AVPlayerItemPlaybackStalledNotification object:item queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){stalled++;}];
    double begin=CACurrentMediaTime(),prev=0,priorPTS=-1,largestPTS=0,largestWall=0,still=0,freeze=0,largestAt=0;
    double heldPicture=0,heldAt=0,turnoverGap=0;
    int n=0,unique=0,plannedBlack=0,turnoverFrames=0;
    uint64_t last=0;
    [player play];
    while(true){@autoreleasepool{
        tick();
        double now=CACurrentMediaTime();
        double elapsed=now-begin;
        if(elapsed>(end-first)+16.)break;
        auto t=[out itemTimeForHostTime:now];
        if(!CMTIME_IS_NUMERIC(t))continue;
        if([out hasNewPixelBufferForItemTime:t]){
            CMTime stamp=kCMTimeInvalid;
            CVPixelBufferRef buffer=[out copyPixelBufferForItemTime:t itemTimeForDisplay:&stamp];
            if(buffer){
                double pts=CMTimeGetSeconds(stamp);
                if(pts>priorPTS){
                    int peak=0;auto hash=signature(buffer,peak);n++;
                    if(prev>0&&pts>first+.15){
                        if(now-prev>largestWall){largestWall=now-prev;largestAt=pts;}
                        largestPTS=fmax(largestPTS,pts-priorPTS);
                    }
                    if(!unique||last!=hash){still=now;unique++;last=hash;}
                    freeze=fmax(freeze,now-still);
                    // Only the source's shutter close and tail are held in black.
                    // Keep testing display time, frame delivery and stall notices
                    // here too. The earlier 28-second playback issue has its own count.
                    bool black=peak<=24&&((pts>=159.92&&pts<160.31)||pts>=226.8);
                    if(black)plannedBlack++;
                    else if(now-still>heldPicture){heldPicture=now-still;heldAt=pts;}
                    if(pts>=25.&&pts<32.){
                        turnoverFrames++;
                        if(prev>0.)turnoverGap=fmax(turnoverGap,now-prev);
                    }
                    prev=now;priorPTS=pts;
                }
                CVPixelBufferRelease(buffer);
            }
        }
        if(CMTimeGetSeconds(t)>=end)break;
    }}
    double seconds=CACurrentMediaTime()-begin;
    [player pause]; [[NSNotificationCenter defaultCenter] removeObserver:listener];
    [item removeOutput:out]; [player replaceCurrentItemWithPlayerItem:nil];
    printf("{\"width\":%.0f,\"height\":%.0f,\"start\":%.4f,\"until\":%.4f,\"seconds\":%.3f,\"lastPTS\":%.6f,\"nativeStalls\":%d,\"presented\":%d,\"changed\":%d,\"maxWallGap\":%.5f,\"maxWallGapAt\":%.3f,\"maxPtsGap\":%.5f,\"heldImage\":%.5f,\"plannedDarkFrames\":%d,\"heldOutsideBlack\":%.5f,\"heldAt\":%.4f,\"turnoverFrames\":%d,\"turnoverGap\":%.5f}\n",
        track.naturalSize.width,track.naturalSize.height,first,end,seconds,priorPTS,stalled,n,unique,largestWall,largestAt,largestPTS,freeze,plannedBlack,heldPicture,heldAt,turnoverFrames,turnoverGap);
    return (n>track.nominalFrameRate*(end-first)*.88 && priorPTS>end-.12 && stalled==0 && largestWall<.22 && heldPicture<.22 && largestPTS<.22 && seconds<end-first+1.5)?0:3;
}}
