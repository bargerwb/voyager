// Integrate the shutter in linear light, before bloom, tone mapping and grain.
// All sub-exposures are evaluated separately, with perspective, moving lights,
// shadows, occlusion and particle motion resolved at that instant.
kernel void expose(texture2d<half,access::read> source[[texture(0)]],
                   texture2d<half,access::read_write> exposed[[texture(1)]],
                   constant uint& index[[buffer(0)]],uint2 id[[thread_position_in_grid]]){
    float4 sample=float4(source.read(id));
    if(index>0) sample=mix(float4(exposed.read(id)),sample,1.f/float(index+1));
    exposed.write(half4(sample),id);
}
kernel void reduceGlow(texture2d<half,access::sample> source[[texture(0)]],texture2d<half,access::write> dest[[texture(1)]],uint2 id[[thread_position_in_grid]]){
    float2 dim=float2(source.get_width(),source.get_height()),uv=(float2(id)*2.+1.)/dim;
    float2 d=1.42/dim;
    float3 v=float3(source.sample(bil,uv).rgb)*.275;
    v+=float3(source.sample(bil,uv+float2(d.x,0)).rgb+source.sample(bil,uv-float2(d.x,0)).rgb+source.sample(bil,uv+float2(0,d.y)).rgb+source.sample(bil,uv-float2(0,d.y)).rgb)*.1125;
    v+=float3(source.sample(bil,uv+d).rgb+source.sample(bil,uv-d).rgb+source.sample(bil,uv+float2(d.x,-d.y)).rgb+source.sample(bil,uv+float2(-d.x,d.y)).rgb)*.06875;
    dest.write(half4(half3(min(v,float3(15.))),1),id);
}
kernel void finishFrame(U[[buffer(0)]],device ushort *out[[buffer(1)]],array<texture2d<half>,7> layers[[texture(0)]],uint2 block[[thread_position_in_grid]]){
    uint w=uint(SZ.x),h=uint(SZ.y);
    float2 chroma=0.;
    for(uint j=0;j<4;j++){
        uint2 i=block*2+uint2(j&1,j>>1);
        float2 uv=(float2(i)+.5)/SZ;
        float2 p=screen(float2(i)+.5,f);
        float3 a=float3(layers[0].read(i).rgb);
        float3 b0=float3(layers[1].sample(bil,uv).rgb);
        float3 b1=float3(layers[2].sample(bil,uv).rgb);
        float3 b2=float3(layers[3].sample(bil,uv).rgb);
        float3 b3=float3(layers[4].sample(bil,uv).rgb);
        float3 b4=float3(layers[5].sample(bil,uv).rgb);
        float3 b5=float3(layers[6].sample(bil,uv).rgb);
        float3 glow=.12*b0+.10*b1+.11*b2+.16*b3+.22*b4+.29*b5;
        float3 c=a+Q[24].x*glow*float3(1.12,.98,.96);
        c+=Q[24].y*clamp(a-b0,-.28*a,.33*a);
        if(SIGNAL&&Q[35].x>.0001)c=exposureFromScene(c,a,glow,p,f);
        else if(Q[35].x>.0001)c=opticalPrint(c,a,glow,p,f,layers);
        c*=Q[1].z*(1.-Q[24].z*smoothstep(.27,2.33,length(p)));
        c=max(float3(0),mix(float3(lum(c)),c,Q[24].w));
        c=rolloff(c);
        c=powr(c,float3(.454545));
        float grain=(rnd(float2(i)+fract(T*.81376)*79.1)-rnd(float2(i)+float2(71.81,10.41)-fract(T*.7231)*17.1));
        c+=grain*Q[25].x*(.22+sqrt(saturate(lum(c))));
        c=saturate(c)*Q[1].w;
        float y=lum(c);
        chroma+=float2(c.b-y,c.r-y)/float2(1.8556,1.5748);
        out[i.x+w*i.y]=ushort(round(64.+876.*y))<<6;
    }
    uint k=w*h+w*block.y+block.x*2;
    out[k]=ushort(round(clamp(512.+224.*chroma.x,64.f,960.f)))<<6;
    out[k+1]=ushort(round(clamp(512.+224.*chroma.y,64.f,960.f)))<<6;
}
