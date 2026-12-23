// A second, independent decode with Apple's native playback stack.
// Local, offline reading. No windows, output audio, uploads or device changes.
#import <AVFoundation/AVFoundation.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#include <chrono>
#include <cstdio>
#include <cmath>
static void require(bool ok, NSString *what) {
    if (!ok) { fprintf(stderr, "%s\n", what.UTF8String); exit(1); }
}
int main(int argc, const char **argv) {
    @autoreleasepool {
        require(argc==2,@"Expected an exported movie.");
        NSURL *url=[NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]];
        AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:@{AVURLAssetPreferPreciseDurationAndTimingKey:@YES}];
        NSArray *v=[asset tracksWithMediaType:AVMediaTypeVideo],*a=[asset tracksWithMediaType:AVMediaTypeAudio];
        require(asset.playable && v.count==1 && a.count==1,@"Missing the expected picture and stereo tracks.");
        AVAssetTrack *track=v.firstObject;
        AVAssetTrack *sound=a.firstObject;
        const auto desc=(CMAudioFormatDescriptionRef)(__bridge CFTypeRef)(sound.formatDescriptions.firstObject);
        const auto format=CMAudioFormatDescriptionGetStreamBasicDescription(desc);
        require(format&&format->mChannelsPerFrame==2&&format->mSampleRate==48000,@"Audio format mismatch.");
        int width=track.naturalSize.width,height=track.naturalSize.height;
        bool hd=width==1920;
        require((width==3840&&height==2160)||(hd&&height==1080),@"Presentation size mismatch.");
        double fps=hd?30000./1001.:60000./1001.;
        require(fabs(track.nominalFrameRate-fps)<.001,@"Playback cadence mismatch.");
        NSError *err=nil;
        AVAssetReader *reader=[AVAssetReader assetReaderWithAsset:asset error:&err];
        require(reader!=nil,err.localizedDescription);
        OSType pf=hd?kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange:kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange;
        NSDictionary *settings=@{(id)kCVPixelBufferPixelFormatTypeKey:@(pf)};
        AVAssetReaderTrackOutput *out=[AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:track outputSettings:settings];
        out.alwaysCopiesSampleData=NO;
        require([reader canAddOutput:out],@"Unavailable native video decoder.");
        [reader addOutput:out];
        require([reader startReading],reader.error.localizedDescription);
        const int expected=(int)llround(CMTimeGetSeconds(track.timeRange.duration)*fps);
        auto start=std::chrono::steady_clock::now();
        int count=0;
        double maxerror=0,hotstart=0,hotend=0;
        while (true) { @autoreleasepool {
            auto buffer=[out copyNextSampleBuffer];
            if (!buffer)break;
            auto pixels=CMSampleBufferGetImageBuffer(buffer);
            require(pixels && CVPixelBufferGetWidth(pixels)==width && CVPixelBufferGetHeight(pixels)==height && CVPixelBufferGetPixelFormatType(pixels)==pf,@"Invalid decoded frame.");
            double t=CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(buffer));
            auto elapsed=std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count();
            if(fabs(t-90.)<.50/fps) hotstart=elapsed;
            if(fabs(t-97.)<.50/fps) hotend=elapsed;
            maxerror=fmax(maxerror,fabs(t-double(count)/fps));
            CFRelease(buffer);
            count++;
        }}
        double sec=std::chrono::duration<double>(std::chrono::steady_clock::now()-start).count();
        require(reader.status==AVAssetReaderStatusCompleted,reader.error.localizedDescription);
        require(count==expected && maxerror<.00002,@"Unexpected frame count or presentation time.");
        printf("{\"native_player_compatible\":true,\"width\":%d,\"height\":%d,\"sample_rate\":48000,\"channels\":2,\"frames\":%d,\"peak_timestamp_error_seconds\":%.9f,\"offline_decode_fps\":%.3f,\"ring_sequence_decode_fps\":%.3f}\n",
         width,height,count,maxerror,count/sec,7*fps/(hotend-hotstart));
    }
    return 0;
}
