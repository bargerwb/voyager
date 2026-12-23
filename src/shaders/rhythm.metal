// The recording drives these shared controls. Each event carries elapsed time,
// measured strength, pitch or variant, and index on the sixteenth-note grid.
// Contributions of previous hits decay in space instead of resetting the frame.
#define SIGNAL (Q[55].y>1.5)
#define PULSE Q[40]
#define BEAT Q[41].x
#define PHRASE Q[41].y
#define ACCENT Q[41].z
#define PAN Q[41].w
inline float packet(float x,float h){
    float q=x/max(.00001f,h);
    return 1./(1.+q*q);
}
inline float wavefront(float travel,float velocity,float width,float4 hit,float life){
    float t=hit.x;
    float gate=hit.y*smoothstep(-.015,.044,t)*(1.-smoothstep(.46*life,life,t));
    float z=travel-velocity*t;
    return gate*(packet(z,width)+.24*packet(z+width*2.1,width*2.6));
}
inline float kickWave(float travel,float velocity,float width,float life,U){
    return wavefront(travel,velocity,width,Q[42],life)+wavefront(travel,velocity,width,Q[43],life);
}
inline float pulseBand(float x,U){
    // Interpolated spectral energy along an aurora, an orbit or a radial spoke.
    float at=saturate(x)*14.999;
    int i=int(at),j=i+1;
    return mix(Q[51+(i>>2)][i&3],Q[51+(j>>2)][j&3],fract(at));
}
inline float noteGlow(float4 note,float delay,float decay){
    float dt=note.x-delay;
    return note.y*smoothstep(-.011,.023,dt)*exp(-max(0.f,dt-.023)/decay);
}
inline float3 prismStar(float2 d,float width,float length0){
    float r=length(d);
    float bars=exp(-abs(d.y)/width-abs(d.x)/length0);
    bars+=.46*exp(-abs(d.x)/(width*.77)-abs(d.y)/(length0*.61));
    return float3(1.,.94,.81)*exp(-r/(width*2.7))+
        float3(.29,.64,1.04)*(.82*bars+.12*exp(-r/(width*13.)));
}
inline float3 dishSong(float3 world,float nv,float dish,float edgeLight,float radius,float ang,float shadow,U){
    float t=Q[37].w,base=Q[38].z;
    float3 hot=lustre(.103+base+.14*sin(.74*t));
    float3 cool=lustre(.58+base-.19*cos(.43*t));
    float3 glow=0.;
    if(dish>.5){
        float rim=packet(abs(radius-1.867),.047);
        float pulse=kickWave(radius,4.80,.096,.61,f);
        float arc=pulseBand(.5+.5*sin(ang+.16*t),f);
        float spoke=powr(.5+.5*cos(16.*ang),19.f)*smoothstep(.38,1.53,radius);
        glow+=(.52*hot+float3(.55,.45,.23))*pulse*(.47+.69*spoke);
        glow+=cool*(rim*(.038+.39*PULSE.y)+.146*spoke)*(.18+1.28*arc);
        // One strike for each note, dancing around the real reflector. A fast
        // polar sweep leaves several decaying notes on the surface at once.
        float3 key=0.;
        for(int i=0;i<4;i++){
            float4 note=Q[46+i];
            float theta=note.z*tau+.781*note.w+note.x*2.5;
            float target=.15+1.57*note.z+.39*note.x;
            float dot0=cos(ang-theta);
            float streak=exp(-5.1*(1.-dot0))*packet(radius-target,.225);
            float chord=exp(-2.4*(1.-dot0))*packet(radius-target,.078);
            float3 dye=lustre(.063+note.z*.58+t*.034);
            float gain=noteGlow(note,.0,.113);
            key+=gain*(.55*chord+streak*1.59)*(dye+.33);
        }
        float throat=1.-smoothstep(.06,.42,radius);
        float macro=Q[55].x==30.?smoothstep(.05,.43,P):0.;
        glow+=key*(.43+.56*Q[39].z);
        glow*=1.-.72*macro;
        glow+=throat*(.048+PULSE.w*.32+Q[25].w*.51)*(1.-.87*macro)*float3(.97,.67,.26);
    }
    // A reflection follows the boom, heaters and instrument housings.
    float z=abs(world.z+world.x*.31)+.21*world.y;
    float sweep=wavefront(z,13.7,.34,Q[44],1.08);
    float metal=packet(world.y+.083+world.z*.058-PAN*.31,.18);
    float proximity=Q[55].x==31.?mix(1.,.167,smoothstep(.08,.92,P)):1.;
    glow+=(.34+1.27*edgeLight)*sweep*(.647*cool+.51*float3(.99,.87,.68))*proximity;
    glow+=(.19+edgeLight)*hot*metal*PULSE.x*proximity;
    glow+=powr(saturate(1.-nv),2.f)*PULSE.z*float3(.34,.59,.99)*(.34+.83*sin(world.z*.69)*sin(world.z*.69));
    return glow*(.52+.48*shadow)*(Q[55].x==30.?.41:.72);
}
inline float3 skyNotes(float2 q,float z,float n,float radius,float power,U){
    if(n<.983)return float3(0.);
    float pitch=fract(n*195.);
    float gloss=PULSE.z*exp(-sq(6.0*(pitch-Q[45].z)))+.62*PULSE.w*exp(-sq(7.2*(pitch-Q[46].z)));
    float rate=exp(-abs(q.x*q.y)/(radius*radius*.21)-z*.034);
    return (lustre(Q[38].z+pitch*.6)+.37)*gloss*(.45*rate+2.4*exp(-z*.56))*power;
}
