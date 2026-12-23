#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <vector>
#include <string>
#include <chrono>
#include <cstdio>
using namespace std;
using Texture=id<MTLTexture>;
using Buffer=id<MTLBuffer>;
using Pipeline=id<MTLRenderPipelineState>;
using Gpu=id<MTLDevice>;
using Enc=id<MTLRenderCommandEncoder>;
using Compute=id<MTLComputePipelineState>;
constexpr int NV=56;
struct Frame { float v[NV][4]; };
static void check(bool yes, NSString *error){
    if(!yes){fprintf(stderr,"Error %s\n",error.UTF8String);exit(2);}
}
static NSData *readFile(NSString *path){
    NSError *err=nil;
    NSData *d=[NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:&err];
    check(d!=nil, [NSString stringWithFormat:@"%@ %@",path,err]);
    return d;
}
int main(int argc,char **argv){@autoreleasepool {
    if(argc<5){fprintf(stderr,"render maps filmE.metal timeline.bin samples\n");return 1;}
    NSString *folder=[NSString stringWithUTF8String:argv[1]];
    auto asset=[&](NSString *name){return readFile([folder stringByAppendingPathComponent:name]);};
    NSString *source=[[NSString alloc] initWithData:readFile([NSString stringWithUTF8String:argv[2]]) encoding:NSUTF8StringEncoding];
    NSData *animation=readFile([NSString stringWithUTF8String:argv[3]]);
    const Frame *ff=(const Frame*)animation.bytes;
    unsigned length=(unsigned)animation.length /sizeof(Frame);
    check(length>0&&animation.length%sizeof(Frame)==0,@"Invalid shot file");
    unsigned exposures=length;
    length=0;
    for(unsigned j=0;j<exposures;){
        unsigned count=max(1,(int)ff[j].v[7][3]);
        check(count<=20&&j+count<=exposures,@"Invalid shutter samples");
        ++length;
        j+=count;
    }
    int w=ff[0].v[0][0],h=ff[0].v[0][1],samples=atoi(argv[4]);
    check(w%2==0&&h%2==0&&w>=64&&h>=64,@"Frame dimensions");
    Gpu gpu=MTLCreateSystemDefaultDevice();
    check(gpu!=nil&&[gpu supportsTextureSampleCount:samples],@"Metal device or sample format");
    fprintf(stderr,"%s | %dx%d | %d samples | %d frames | %d exposures\n",gpu.name.UTF8String,w,h,samples,length,exposures);
    auto queue=[gpu newCommandQueue];
    NSError *e=nil;
    auto library=[gpu newLibraryWithSource:source options:nil error:&e];
    check(library!=nil,e.localizedDescription);
    auto pass=[&](NSString *vp,NSString *fp,bool depth=false,bool additive=false)->Pipeline{
        MTLRenderPipelineDescriptor *p=[MTLRenderPipelineDescriptor new];
        p.vertexFunction=[library newFunctionWithName:vp];
        if(!depth){
            p.fragmentFunction=[library newFunctionWithName:fp];
            p.rasterSampleCount=samples;
            auto a=p.colorAttachments[0];a.pixelFormat=MTLPixelFormatRGBA16Float;
            if(additive){
                a.blendingEnabled=YES;
                a.sourceRGBBlendFactor=MTLBlendFactorOne;
                a.destinationRGBBlendFactor=MTLBlendFactorOneMinusSourceAlpha;
                a.sourceAlphaBlendFactor=MTLBlendFactorOne;
                a.destinationAlphaBlendFactor=MTLBlendFactorOneMinusSourceAlpha;
            }
        }
        p.depthAttachmentPixelFormat=MTLPixelFormatDepth32Float;
        NSError *err=nil; auto ps=[gpu newRenderPipelineStateWithDescriptor:p error:&err];check(ps!=nil,err.localizedDescription);
        return ps;
    };
    auto compute=[&](NSString *name)->Compute{
        NSError *err=nil;auto f=[library newFunctionWithName:name]; check(f!=nil,name);
        auto c=[gpu newComputePipelineStateWithFunction:f error:&err];check(c!=nil,err.localizedDescription);return c;
    };
    Pipeline backdrop=pass(@"fullscreen",@"scene"), ship=pass(@"craft",@"hull"),shadow=pass(@"castShadow",nil,true);
    Pipeline surfacePass=pass(@"terrainVertex",@"lavaRock");
    Pipeline fx=pass(@"billboards",@"particle",false,true);
    Pipeline radio=pass(@"radiowaves",@"particle",false,true);
    Compute shutter=compute(@"expose"),pyramid=compute(@"reduceGlow"),output=compute(@"finishFrame");
    MTLDepthStencilDescriptor *z=[MTLDepthStencilDescriptor new];
    z.depthCompareFunction=MTLCompareFunctionLess;z.depthWriteEnabled=YES;
    auto depth=[gpu newDepthStencilStateWithDescriptor:z];
    z.depthWriteEnabled=NO; auto skyDepth=[gpu newDepthStencilStateWithDescriptor:z];
    auto buf=[&](NSString *name)->Buffer{
        auto d=asset(name);return [gpu newBufferWithBytes:d.bytes length:d.length options:MTLResourceStorageModeShared];
    };
    Buffer mesh=buf(@"probe.bin"),tracks=buf(@"paths.bin");
    NSArray *names=@[@"sky",@"day",@"night",@"cloud",@"luna",@"jove",@"sat",@"ice",@"uranus",@"neptune",@"ioC",@"gold",@"dot",@"noise",@"m0",@"m1",@"m2",@"label",@"storm",@"triton",@"reliefC",@"strataC"];
    Texture maps[22]={};
    for(unsigned i=0;i<names.count;i++){@autoreleasepool{
        NSData *blob=asset([names[i] stringByAppendingString:@".tex"]);
        const unsigned *b=(const unsigned*)blob.bytes;
        auto pf=b[2]?MTLPixelFormatRGBA16Float:MTLPixelFormatRGBA8Unorm;
        auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:pf width:b[0] height:b[1] mipmapped:YES];
        d.storageMode=MTLStorageModeShared;d.usage=MTLTextureUsageShaderRead;
        Texture m=maps[i]=[gpu newTextureWithDescriptor:d];
        check(m!=nil && blob.length==12+b[0]*b[1]*(b[2]?8:4),names[i]);
        [m replaceRegion:MTLRegionMake2D(0,0,b[0],b[1]) mipmapLevel:0 withBytes:b+3 bytesPerRow:b[0]*(b[2]?8:4)];
    }}
    auto blit=[queue commandBuffer];auto b=[blit blitCommandEncoder];
    for(unsigned i=0;i<names.count;i++) [b generateMipmapsForTexture:maps[i]];
    [b endEncoding];[blit commit];
    auto surface=[&](int W,int H,MTLPixelFormat format,int sm,bool transient,bool dest=false)->Texture{
        auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:format width:W height:H mipmapped:NO];
        if(sm>1){d.textureType=MTLTextureType2DMultisample;d.sampleCount=sm;}
        d.storageMode=transient?MTLStorageModeMemoryless:MTLStorageModePrivate;
        d.usage=transient?MTLTextureUsageRenderTarget:(MTLTextureUsageShaderRead|(dest?MTLTextureUsageShaderWrite:MTLTextureUsageRenderTarget));
        Texture tex=[gpu newTextureWithDescriptor:d];check(tex!=nil,@"Render texture");return tex;
    };
    auto colorFormat=MTLPixelFormatRGBA16Float;
    auto scene=surface(w,h,colorFormat,1,false);
    auto integrated=surface(w,h,colorFormat,1,false,true);
    auto aa=samples>1?surface(w,h,colorFormat,samples,true):scene;
    auto zbuf=surface(w,h,MTLPixelFormatDepth32Float,samples,true);
    auto light=surface(4096,4096,MTLPixelFormatDepth32Float,1,false);
    Texture blur[6];
    for(int i=0;i<6;i++)blur[i]=surface((w+(2<<i)-1)/(2<<i),(h+(2<<i)-1)/(2<<i),colorFormat,1,false,true);
    Buffer pixels[3];id<MTLCommandBuffer> commands[3]={};
    for(int i=0;i<3;i++)pixels[i]=[gpu newBufferWithLength:w*h*3 options:MTLResourceStorageModeShared];
    [blit waitUntilCompleted];check(!blit.error,blit.error.localizedDescription);
    auto t0=chrono::steady_clock::now();
    auto elapsed=[&](){return chrono::duration<double>(chrono::steady_clock::now()-t0).count();};
    auto flush=[&](int i){
        [commands[i] waitUntilCompleted];check(!commands[i].error,commands[i].error.localizedDescription);
        check(fwrite(pixels[i].contents,1,w*h*3,stdout)==size_t(w*h*3),@"Stream output");
        commands[i]=nil;
    };
    unsigned start=0;
    for(unsigned n=0;n<length;n++){@autoreleasepool {
        int slot=n%3;if(n>=3)flush(slot);
        unsigned count=max(1,(int)ff[start].v[7][3]);
        auto cb=commands[slot]=[queue commandBuffer];
        for (unsigned sub=0; sub<count; sub++) {
            const auto &f=ff[start+sub];check(f.v[0][0]==w&&f.v[0][1]==h,@"Resized frame");
            bool hasShip=f.v[6][3]>0;
            if(hasShip){
                auto s=[MTLRenderPassDescriptor renderPassDescriptor];
                s.depthAttachment.texture=light;s.depthAttachment.loadAction=MTLLoadActionClear;s.depthAttachment.clearDepth=1.;s.depthAttachment.storeAction=MTLStoreActionStore;
                Enc enc=[cb renderCommandEncoderWithDescriptor:s];
                [enc setRenderPipelineState:shadow];[enc setDepthStencilState:depth];
                [enc setVertexBytes:&f length:sizeof(Frame) atIndex:0];[enc setVertexBuffer:mesh offset:0 atIndex:1];
                [enc setDepthBias:0.00002 slopeScale:1.2 clamp:0.0004];
                [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:mesh.length/48];[enc endEncoding];
            }
            auto s=[MTLRenderPassDescriptor renderPassDescriptor];
            auto color=s.colorAttachments[0];color.texture=aa;color.loadAction=MTLLoadActionDontCare;
            color.storeAction=samples>1?MTLStoreActionMultisampleResolve:MTLStoreActionStore;
            if(samples>1)color.resolveTexture=scene;
            s.depthAttachment.texture=zbuf;s.depthAttachment.loadAction=MTLLoadActionClear;s.depthAttachment.clearDepth=1.;s.depthAttachment.storeAction=MTLStoreActionDontCare;
            Enc enc=[cb renderCommandEncoderWithDescriptor:s];
            [enc setVertexBytes:&f length:sizeof(Frame) atIndex:0];[enc setFragmentBytes:&f length:sizeof(Frame) atIndex:0];
            for(unsigned i=0;i<names.count;i++)[enc setFragmentTexture:maps[i] atIndex:i];
            [enc setRenderPipelineState:backdrop];[enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            if((int)f.v[0][3]==11){
                [enc setRenderPipelineState:surfacePass];
                [enc setDepthStencilState:depth];
                [enc setVertexTexture:maps[20] atIndex:0];
                [enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:3074 instanceCount:1536];
                [enc setDepthStencilState:skyDepth];
            }
            if(f.v[28][0]>0){
                [enc setRenderPipelineState:fx];[enc setVertexBuffer:tracks offset:0 atIndex:1];
                [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 instanceCount:(unsigned)f.v[28][0]];
            }
            if(hasShip){
                [enc setRenderPipelineState:ship];[enc setDepthStencilState:depth];[enc setFragmentTexture:light atIndex:22];
                [enc setVertexBuffer:mesh offset:0 atIndex:1];
                [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:mesh.length/48];
            }
            if(f.v[55][1]>1.5&&(f.v[36][0]>0||f.v[36][1]>0)){
                const unsigned total=f.v[36][0]>0?4096*7:((int)f.v[0][3]==6?512*168:1024*18);
                [enc setRenderPipelineState:radio];
                [enc setDepthStencilState:skyDepth];
                [enc setVertexBytes:&f length:sizeof(Frame) atIndex:0];
                [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 instanceCount:total];
            }
            [enc endEncoding];
            if(count>1) {
                auto hq=[cb computeCommandEncoder];
                [hq setComputePipelineState:shutter];
                [hq setTexture:scene atIndex:0];[hq setTexture:integrated atIndex:1];
                [hq setBytes:&sub length:sizeof(sub) atIndex:0];
                [hq dispatchThreads:MTLSizeMake(w,h,1) threadsPerThreadgroup:MTLSizeMake(16,8,1)];
                [hq endEncoding];
            }
        }
        const auto &f=ff[start+count/2];
        auto plate=count>1?integrated:scene;
        start+=count;
        auto c=[cb computeCommandEncoder];
        auto dispatch=[&](int X,int Y){[c dispatchThreads:MTLSizeMake(X,Y,1) threadsPerThreadgroup:MTLSizeMake(16,8,1)];};
        [c setComputePipelineState:pyramid];
        for(int i=0;i<6;i++){
            [c setTexture:i==0?plate:blur[i-1] atIndex:0];[c setTexture:blur[i] atIndex:1];
            dispatch((int)blur[i].width,(int)blur[i].height);
            [c memoryBarrierWithScope:MTLBarrierScopeTextures];
        }
        [c setComputePipelineState:output];[c setTexture:plate atIndex:0];
        for(int i=0;i<6;i++) [c setTexture:blur[i] atIndex:i+1];
        [c setBytes:&f length:sizeof(Frame) atIndex:0];[c setBuffer:pixels[slot] offset:0 atIndex:1];
        dispatch(w/2,h/2);[c endEncoding];[cb commit];
        if((n+1)%120==0)fprintf(stderr,"%d/%d %.2f fps\n",n+1,length,(n+1)/elapsed());
    }}
    for(int j=max(0,(int)length-3);j<int(length);j++)flush(j%3);
    fflush(stdout);fprintf(stderr,"%d finished, %.3fs  %.2f fps\n",length,elapsed(),length/elapsed());
    return 0;
}}
