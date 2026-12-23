#include <metal_stdlib>
using namespace metal;
constant float pi=3.141592653589793f,tau=6.283185307179586f;
constant float3 sunColor=float3(1.0,.87,.69);

typedef array<texture2d<float>,22> Maps;
struct Frame{float4 a[56];};
#define U constant Frame& f
#define Q f.a
#define SZ Q[0].xy
#define T Q[0].z
#define MODE int(Q[0].w)
#define P Q[1].x
#define DT Q[1].y
#define AT (P*DT)
#define LENS Q[2].w
#define ASP (SZ.x/SZ.y)
#define M thread const Maps& m
constexpr sampler wrap(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy(4));
constexpr sampler edge(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::linear);
constexpr sampler bil(coord::normalized,address::clamp_to_edge,filter::linear);
inline float sq(float x){return x*x;}
inline float lum(float3 c){return dot(c,float3(.2126,.7152,.0722));}
inline float3 lin(float3 a){return a*a*(.72+.28*a);}
inline float2 rot(float2 p,float a){return float2(p.x*cos(a)-p.y*sin(a),p.y*cos(a)+p.x*sin(a));}
inline float h1(float x){return fract(sin(fmod(x,437.2f)*12.9898f)*43758.5453f);}
inline float3 hash3(float x){
    float3 p=fract(x*float3(.1031,.1030,.0973));p+=dot(p,p.yzx+33.33);return fract((p.xxy+p.yzz)*p.zyx);
}
inline float rnd(float2 p){float3 a=fract(p.xyx*.1031);a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);}
inline float3 camera(float3 r,U){return Q[3].xyz*r.x+Q[4].xyz*r.y+Q[5].xyz*r.z;}
inline float3 eyeCoords(float3 v,U){return float3(dot(v,Q[3].xyz),dot(v,Q[4].xyz),dot(v,Q[5].xyz));}
inline float2 screen(float2 pix,U){return ((pix*2.-SZ)/SZ.y)*float2(1,-1);}
inline float3 ray(float2 p,U){return normalize(float3(p*LENS,1.));}
inline float2 sphereUV(float3 n,float3 axis,float spin){
    float3 r=normalize(cross(axis,float3(0,0,-1))),a=cross(r,axis);
    // Screen x increases rightward. Map longitude increases eastward.
    return float2(.5-atan2(dot(n,r),dot(n,a))/tau+spin,.5-asin(clamp(dot(n,axis),-1.f,1.f))/pi);
}
inline float2 skyUV(float3 n){return float2(.5+atan2(n.z,n.x)/tau,.5-asin(clamp(n.y,-1.f,1.f))/pi);}
inline float2 hit(float3 d,float3 c,float r){
    float a=dot(c,d); float b=sq(r)-dot(c-d*a,c-d*a);
    return float2(a-sqrt(max(0.f,b)),b);
}
inline float3 rolloff(float3 c){
    float h=max(c.r,max(c.g,c.b));if(h<1e-6)return float3(0);
    float3 mapped=(c*(2.51*c+.03))/(c*(2.43*c+.59)+.14);
    float3 hue=(c/h)*((h*(2.51*h+.03))/(h*(2.43*h+.59)+.14));
    return saturate(mix(mapped,hue,.26/(1.+h*.1)));
}
// A continuous, warm cyan-to-rose spectrum. No frame-seeded colour.
inline float3 lustre(float cycle){
    float3 t=.5+.5*cos(tau*(cycle+float3(.016,.686,.352)));
    t=t*t;
    return float3(.022,.013,.038)+t*float3(1.15,.79,1.21)+t.y*float3(.032,0.,.32)+t.z*float3(.058,.019,0.);
}
#include "rhythm.metal"
inline float3 heavens(float3 d,U,M){
    float3 r=camera(d,f);
    r.xz=rot(r.xz,Q[11].x);
    r.xy=rot(r.xy,Q[11].y);
    r.yz=rot(r.yz,Q[11].z);
    float2 uv=skyUV(r);
    float3 env=m[0].sample(wrap,uv,level(.18)).rgb;
    float3 cloud=m[0].sample(wrap,uv,level(3.75)).rgb;
    float3 mb=float3(.68,.80,1.14)*mix(env,cloud,.23)*Q[11].w;
    mb+=float3(.00022,.00048,.00131)*min(1.f,Q[11].w);
    // Randomized stellar cores on a camera-independent celestial sphere.
    for(int i=0;i<2;i++){
        float2 sc=float2(2,1)*(i==0?1200.:430.);
        float2 pp=uv*sc,g=floor(pp);
        float n=rnd(g+32.15);
        float2 q=(fract(pp)-.5)-.31*(float2(rnd(g+33.83),rnd(g+18.1))*2.-1.);
        q.x*=max(.2f,cos((uv.y-.5)*pi));
        float dx=2.*LENS*sc.y/(pi*SZ.y);
        float rad=max(dx*.62,i==0?.035:.009);
        float z=dot(q,q)/(rad*rad);
        float energy=(i==0?1.2:4.)*smoothstep(i==0?.954:.987,1.f,n);
        float3 tint=mix(float3(.4,.65,1.),float3(1.,.68,.37),rnd(g+9.8));
        if(Q[35].x>.0001&&i==1)mb+=(SIGNAL?.44:1.)*Q[35].x*skyNotes(q,z,n,rad,energy,f);
        mb+=tint*(exp(-z)+.020*exp(-z*.041))*energy*sqrt(max(.0f,Q[11].w))*min(1.f,1600.f/SZ.y+.22);
    }
    return max(float3(0.),mb);
}
inline float3 flare(float2 p,U) {
    float2 r=p-Q[12].xy;
    float k=Q[12].z,sz=max(.006f,Q[12].w),d=length(r)/sz;
    if(k<=0.)return float3(0);
    float theta=atan2(r.y,r.x);
    float core=(1.-smoothstep(.85,1.08,d))*32.+7.*exp(-d*.75)+.64/(.05+.12*d*d)+.075*exp(-.033*d);
    float spikes=pow(max(0.f,.5+.5*cos(10.*theta+.56)),18.f)*.55*exp(-.30*d);
    float streak=exp(-abs(r.y)*680.-abs(r.x)*2.6)*.38;
    return k*(sunColor*(core+spikes)+float3(.72,.83,1.)*streak);
}
vertex float4 fullscreen(uint id[[vertex_id]]){
    return float4(id==1?3.:-1.,id==2?3.:-1.,.999,1);
}
struct Vertex {float4 pm,na,uv;};
struct HullIn {
    float4 pos [[position]];
    float3 world,n;
    float2 uv;
    float material[[flat]];
};
inline float4 occlusionMap(float3 p,U){
    float3 v=p-float3(0,.55,.7);
    return float4(dot(v,Q[8].xyz)/7.25,dot(v,Q[9].xyz)/7.25,.5-dot(v,Q[6].xyz)/35.,1.);
}
vertex float4 castShadow(uint id[[vertex_id]],U[[buffer(0)]],device const Vertex *verts[[buffer(1)]]){return occlusionMap(verts[id].pm.xyz,f);}
vertex HullIn craft(uint id[[vertex_id]],U[[buffer(0)]],device const Vertex *verts[[buffer(1)]]){
    Vertex a=verts[id];float3 v=eyeCoords(a.pm.xyz-Q[2].xyz,f);
    float4 pos=float4((v.xy/LENS+Q[10].xy*v.z)/float2(ASP,1.),v.z-.019,v.z);
    return HullIn{pos,a.pm.xyz,a.na.xyz,a.uv.xy,a.pm.w};
}
inline float vis(float3 world,float3 n,U,depth2d<float> sh) {
    float3 uv=occlusionMap(world+.0024*n,f).xyz;
    uv.xy=uv.xy*float2(.5,-.5)+.5;
    if(min(uv.x,uv.y)<.001||max(uv.x,uv.y)>.999)return 1.;
    constexpr sampler sc(coord::normalized,address::clamp_to_edge,filter::linear,compare_func::less_equal);
    float sum=0;
    for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++)sum+=sh.sample_compare(sc,uv.xy+float2(i,j)*.00029,uv.z-.00007);
    return sum/9.;
}
inline float specular(float3 n,float3 v,float3 l,float rough,float f0){
    float3 h=normalize(l+v);float ndh=max(.0f,dot(n,h)),ndl=max(.001f,dot(n,l)),ndv=max(.001f,dot(n,v));
    float f=f0+(1.-f0)*powr(1.-saturate(dot(v,h)),5.f);
    float k=.5*rough*rough;
    float ggx=sq(rough*rough)/max(.000001f,pi*sq((ndh*ndh)*(sq(rough*rough)-1.)+1.));
    return ggx*f*.25*ndl/(mix(ndv,1.f,k)*mix(ndl,1.f,k));
}
fragment float4 hull(HullIn a[[stage_in]],bool front[[front_facing]],U[[buffer(0)]],Maps m[[texture(0)]],depth2d<float> sh[[texture(22)]]){
    float3 n=normalize(a.n),v=normalize(Q[2].xyz-a.world),l=Q[6].xyz;
    if(dot(n,v)<0)n=-n;
    float3 color=float3(.88,.63,.28);
    int mat=int(a.material);
    if(mat==0)color=m[14].sample(wrap,a.uv).rgb;
    if(mat==2)color=m[15].sample(wrap,a.uv).rgb;
    if(mat==3)color=m[16].sample(wrap,a.uv).rgb;
    float metal=mat==1?1.:saturate((color.r-color.b-.045)*4.);
    float ao=lum(color);
    float3 gp=a.world*float3(1,1.06,1.1);
    float2 s=float2(gp.x+gp.z*.81,gp.y+gp.z*.41);
    float4 grain=m[13].sample(wrap,s*.983).rgba-.5;
    float4 foil=m[13].sample(wrap,s*.28).rgba-.5;
    float dish=mat==2&&a.world.y>.45?1.:0.;
    float crinkle=mat==0&&ao<.36?.31:.01;
    n=normalize(n+(grain.xyz+foil.yzx*2.)*(crinkle+.08*metal));
    float shadow=vis(a.world,n,f,sh),nl=saturate(dot(n,l)),nv=saturate(dot(n,v));
    float3 diff=lin(color)*mix(1.,.76,dish);
    diff=max(diff,float3(.013,.015,.019));
    // Faint surface joints and machining rings prevent smooth reflectors
    // from turning into blank patches at macro focus.
    float radius=length(a.world.xz);
    float ang=atan2(a.world.x,a.world.z);
    if(dish>.5&&radius>.10){
        float band=abs(fract(ang*16./tau+.5)-.5)*radius*.393;
        float radial=abs(fract(radius*2.17+.5)-.5);
        float edgeWidth=clamp(fwidth(radius),.0003f,.013f);
        float panel=1.-smoothstep(.00045,.00145+edgeWidth,band);
        float lathe=1.-smoothstep(.001,.003+2.*edgeWidth,radial);
        float t=1.-smoothstep(.002,.012,edgeWidth);
        diff*=1.+t*(.023*grain.r-.082*panel-.053*lathe+.014*sin(ang*16.));
        diff+=float3(.018,.021,.026)*(.67+.33*radius);
    }
    float3 R=reflect(-v,n);
    float3 ambient=Q[7].xyz*(.27+.73*sq(.5+.5*dot(n,float3(0,1,0))))+float3(.009,.012,.021);
    float edgeLight=powr(1.-nv,3.0f);
    float rough=clamp(.44-.16*metal+.19*dish+.09*grain.b+.2*foil.a,.19f,.85f);
    float sp=specular(n,v,l,rough,.064+.54*metal);
    float3 cs=mix(float3(1.),float3(1.,.64,.22),metal);
    float3 rim=Q[7].xyz*(.18+1.1*edgeLight)*(.38+.62*abs(R.y));
    float3 hdr=diff*ambient + cs*rim + sunColor*Q[6].w*shadow*(diff*nl+cs*min(sp,12.f));
    hdr+=Q[6].w*edgeLight*float3(.22,.18,.13)*powr(saturate(dot(-v,l)),3.f)*shadow;
    // Music-driven specular sweep. Only the two exposed arpeggios have it.
    if(Q[25].w>0.){
        float glint=Q[25].w*exp(-sq((dot(a.world,float3(.33,1.,.48))-Q[26].y)*2.1));
        hdr+=float3(1.,.63,.19)*glint*(.027+.45*edgeLight+.21*metal+.19*min(1.f,sp));
    }
    if(dish>.5){
        float grazing=powr(1.-nv,4.f);
        hdr+=float3(.10,.175,.31)*grazing*(.25+.75*shadow);
        hdr*=.80+.20*smoothstep(.0,1.8,radius)+.05*sin(ang*2.+.54);
    }
    if(SIGNAL){
        hdr=alloy(hdr,a.world,n,v,R,dish,metal,shadow,edgeLight,radius,ang,f);
    }else if(Q[35].x>.0001){
        // Spectral plating follows metal normals and position even in shadow.
        // The curved dish carries a travelling, concentric Fresnel pattern.
        float phase=Q[37].w, bass=Q[37].x, treble=Q[37].y;
        float wave=radius*3.8+.13*sin(ang*8.+phase*.58)*radius+.12*foil.r;
        float fringe=Q[38].z+.25*nv+.41*R.y+.18*R.x+.087*phase+.027*bass;
        fringe+=mix(.12*sin(4.*gp.z+2.66*gp.x-.91*phase),.15*wave,dish);
        float3 coat=lustre(fringe);
        float3 core=lustre(fringe+.41);
        float fuzz=.16+.84*shadow;
        float narrow=.011+abs(sin(pi*(wave-.73*phase)));
        float wire=.065/(.065+narrow*narrow);
        float oscillator=powr(.5+.5*sin(.6*phase+dot(a.world,float3(4.,11.,8.))),4.f);
        float3 skin=hdr*(float3(.24)+coat*1.09)+lum(hdr)*core*.21;
        skin+=coat*(.011+.052*shadow+.36*edgeLight+.11*oscillator)*(.8+.45*treble);
        skin+=core*(.055+.14*fuzz)*wire*dish*(.78+.29*bass+.66*Q[39].z);
        skin+=core*(.010+.47*edgeLight)*(.39+.53*metal+.52*Q[39].z);
        float sheen=Q[35].x*min(.94f,.63f*Q[35].y);
        hdr=mix(hdr,skin,sheen);
        if(Q[55].x==30.){
            // In the harp macro let separate lights reveal the surface from
            // shadow and avoid magnifying the feed into a white disc.
            hdr*=mix(float3(.49,.49,.58),float3(.102,.125,.194),smoothstep(.081,.52,P));
            float diffraction=packet(sin(31.*radius+1.35*cos(8.*ang)-phase*1.9),.17);
            hdr+=diffraction*coat*.063*smoothstep(.20,.79,radius);
        }
        hdr+=dishSong(a.world,nv,dish,edgeLight,radius,ang,shadow,f)*Q[35].x;
    }
    hdr*=1.+grain.b*.038;
    return float4(max(hdr,float3(0)),1.);
}
