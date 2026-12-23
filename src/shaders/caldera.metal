// Low flight over a synthetic relief mesh measured in kilometers.
// The buried lake under the dark plates shines through fissures and the margins.
struct RockFace { float4 position[[position]]; float3 world; float2 uv; };
vertex RockFace terrainVertex(uint i[[vertex_id]],uint j[[instance_id]],U[[buffer(0)]],texture2d<float> dem[[texture(0)]]) {
    float2 uv=float2(i>>1,j+(i&1))/1536.;
    float2 xz=(uv-.5)*132.;
    float height=dem.sample(bil,uv,level(0.f)).r;
    float3 pt=float3(xz.x,height,xz.y);
    float3 v=eyeCoords(pt-Q[2].xyz,f);
    float4 out=float4((v.xy/LENS+Q[10].xy*v.z)/float2(ASP,1.),v.z-.019,v.z);
    return RockFace{out,pt,uv};
}
inline float2 shards(float2 uv){
    float2 cell=floor(uv),p=fract(uv),best=float2(20.);
    float shade=0.;
    for(int x=-1;x<=1;x++)for(int y=-1;y<=1;y++){
        float2 off=float2(x,y),key=off+cell;
        float2 v=off+.12+.76*float2(rnd(key),rnd(key+42.1))-p;
        float s=dot(v,v);
        if(s<best.x) {best=float2(s,best.x);shade=rnd(key+.527);}
        else best.y=min(best.y,s);
    }
    return float2(sqrt(best.y)-sqrt(best.x),shade);
}
fragment float4 lavaRock(RockFace h[[stage_in]],U[[buffer(0)]],Maps m[[texture(0)]]) {
    float3 v=normalize(Q[2].xyz-h.world);
    float4 base=m[20].sample(edge,h.uv);
    float4 mat=m[21].sample(edge,h.uv);
    float2 p=h.world.xz;
    float2 texC=p*.007+float2(.27,.35)*h.world.y*.026;
    float4 broad=m[13].sample(wrap,texC)-.5;
    float4 grain=m[13].sample(wrap,texC*5.51+.0061*broad.rg)-.5;
    float4 fines=m[13].sample(wrap,texC*19.34+.0042*grain.ab)-.5;
    float2 rd=base.yz;
    float rim=base.w+grain.r*.039+fines.b*.006;
    float lake=1.-smoothstep(.964,1.01,rim);
    float3 light=normalize(float3(-1.,.436,-.56));
    float3 slope=float3(-rd.x,1.,-rd.y);
    float3 normal=normalize(slope+(grain.xyz*.71+fines.bgr*.52+broad.zxy*.41)*(1.-.74*lake));
    float contact=saturate(dot(normal,light));
    float grade=smoothstep(.29,.68,mat.b+grain.y*.19+broad.g*.45);
    float veins=abs(sin(h.world.y*29.+mat.a*14.+broad.b*2.96+fines.r*.73));
    float layer=.86+.12*veins+.33*grain.r+.28*fines.g+.21*broad.a;
    float slab=smoothstep(.63,1.15,length(rd)+.2*broad.r);
    float3 rock=mix(float3(.056,.029,.021),float3(.46,.209,.074),grade);
    float sulfur=smoothstep(.37,.76,.54*mat.a+.52*mat.b+.44*broad.z+.25*grain.b);
    rock=mix(rock,float3(.62,.43,.20),sulfur*.61);
    rock=mix(rock,float3(.072,.045,.041),slab*.78);
    rock=mix(rock,float3(.029,.019,.024),exp(-abs(rim-1.1)*3.)*.96);
    float3 skyLight=float3(.062,.089,.157)*(.66+.34*normal.y);
    float3 sun=float3(1.45,1.07,.68)*contact*mat.r*1.44;
    float3 col=rock*layer*(skyLight*mat.g+sun);
    float3 hot=float3(1.,.119,.005);
    float vent=length(p*float2(.74,1.15)+.21*grain.xy);
    float hotSpot=exp(-vent*.54);
    float wall=exp(-max(.0f,rim-1.)*6.1);
    float facing=dot(normal,normalize(float3(-p.x,.49,-3.67-p.y)));
    float bounce=.19+.83*max(0.f,facing);
    col+=hot*(.43*wall+.97*hotSpot)*bounce*(.83+grain.r+fines.r*.27)*layer;
    if(lake>0.) {
        float2 curl=(p+.32*broad.zw+.177*grain.yz+.038*fines.rg)*float2(1.,1.37);
        curl+=.104*float2(sin(p.y*1.6+AT*.4),cos(p.x*1.2-AT*.37));
        curl+=.13*sin(p.yx*2.26+1.21*broad.zw);
        float2 plate=shards(rot(curl,.29)*1.68);
        float2 fragment2=shards(rot(curl,-.34)*5.9);
        float heat=.29+.39*sin(2.1*p.x+2.5*p.y+T*.66+broad.g*4.)+.51*broad.x+.41*grain.g;
        float burn=.048+1.08*smoothstep(.116,.73,heat);
        float width=.009+.049*burn+.088*hotSpot;
        float cracks=1.-smoothstep(width*.23,width,plate.x);
        float thin=(1.-smoothstep(.006,.045,fragment2.x))*burn;
        float edgeHeat=exp(-abs(rim-.94)*45.);
        float glow=(cracks*(.07+1.07*burn)+.33*thin+1.27*edgeHeat)*(.64+2.9*hotSpot);
        float churn=.16*sin(AT*1.8+20.*p.x+12.*p.y+12.*grain.y)+.13*sin(AT*3.2+32.*p.y+14.*fines.a);
        glow*=1.+churn;
        float ribbon=exp(-abs(p.y-.33*sin(2.6*p.x)-.53*p.x-.24*grain.b)*6.);
        glow+=ribbon*hotSpot*(3.+1.2*sin(p.x*3.+T*1.4))+hotSpot*.067;
        glow*=.83+.36*fines.r+.49*grain.x;
        float3 basalt=float3(.013,.018,.028)*(.18+.68*plate.y+.77*contact+.26*grain.z);
        basalt+=hot*(.022+.32*burn)*exp(-plate.x*10.);
        float sheen=powr(saturate(dot(normal,normalize(v+light))),15.f);
        basalt+=float3(.074,.052,.046)*sheen*mat.r;
        float3 radiance=float3(1.65,.145,.001)*glow+float3(.71,.38,.036)*sq(glow)*.46;
        if(Q[35].x>.001){
            float wave=kickWave(vent,12.,.71,.84,f);
            float step=noteGlow(Q[46],.0,.096);
            float curl=abs(p.y-p.x*.36-.4*sin(1.52*p.x+T));
            float flame=.61*step*packet(curl,.39)+.42*PULSE.x*hotSpot;
            radiance+=float3(1.,.43,.106)*glow*(wave+flame)*2.46;
            radiance+=lustre(.007+.23*Q[46].z)*(wave*.136+flame*.26);
        }
        col=mix(col,basalt+radiance,lake);
    }
    float dist=length(h.world-Q[2].xyz);
    col+=float3(.081,.106,.145)*smoothstep(24.,83.,dist);
    return float4(max(col,0.),1.);
}
