// Macro study of a pickup over a groove. Distances relative to the pickup tip.
inline float barrel(float3 p,float h,float r){
    float2 q=float2(length(p.xz)-r,abs(p.y)-h);
    return min(max(q.x,q.y),0.f)+length(max(q,float2(0)));
}
inline float2 closer(float2 x,float d,float k){return d<x.x?float2(d,k):x;}
inline float2 pickup(float3 p){
    float3 tip=p;
    tip.xy=rot(tip.xy,.095);
    float2 a=abs(tip.xz);
    float prism=max(max(a.x,a.y),dot(a,float2(.707107)));
    float diamond=max((prism-.38*tip.y-.003)*.93,max(-tip.y,tip.y-.24));
    float2 dist=float2(diamond,1.);
    dist=closer(dist,barrel(tip-float3(0,.267,0),.083,.081)-.004,2.);
    dist=closer(dist,barrel(tip-float3(0,.335,0),.031,.102)-.004,3.);
    float3 v=p-float3(-.036,.424,.0);
    v.yz=rot(v.yz,-.13);
    v.xy=rot(v.xy,1.112);
    dist=closer(dist,barrel(v-float3(0,2.25,0),2.375,.108)-.023,2.);
    dist=closer(dist,barrel(v-float3(0,-.117,0),.012,.112)-.012,3.);
    dist=closer(dist,barrel(v-float3(0,.16,0),.024,.132)-.011,3.);
    dist=closer(dist,barrel(v-float3(0,1.82,0),1.15,.147)-.026,4.);
    dist=closer(dist,barrel(v-float3(0,.79,0),.083,.175)-.009,3.);
    return dist;
}
inline float3 needle(float2 p,float3 base,U,M){
    float2 uv=rot((p-Q[27].xy),Q[22].z*.42)*Q[27].z;
    float a=.20+.2*P;
    float3 eye=float3(0,sin(a),cos(a))*4.26;
    float3 d=normalize(float3(uv.x,uv.y*cos(a),-uv.y*sin(a))-eye);
    float ht=Q[27].w;
    eye.y-=ht;
    float3 pt=eye; float2 res=0.;float t=1.86;
    for(int i=0;i<65;i++){
        pt=eye+t*d;res=pickup(pt);
        if(res.x<.00041||t>5.96||pt.y<-.001)break;
        t+=res.x*.86;
    }
    float2 floorPos=uv*float2(1.,2.8);
    float shadow=exp(-sq(length(floorPos)*11.))*.72+exp(-sq(length(floorPos-float2(.16,.02))*2.45))*.42;
    base*=1.-saturate(shadow*exp(-3.*ht));
    base+=float3(.39,.63,1.)*.36*exp(-abs(uv.x+.002)*40.-abs(uv.y+.068+ht)*9.)*smoothstep(.0,.08,-uv.y);
    if(res.x<.00041 && pt.y>=-.001 && t<5.96){
        float2 e=float2(.00094,0.);
        float3 n=normalize(float3(pickup(pt+e.xyy).x-pickup(pt-e.xyy).x,pickup(pt+e.yxy).x-pickup(pt-e.yxy).x,pickup(pt+e.yyx).x-pickup(pt-e.yyx).x));
        float3 R=reflect(d,n);
        float3 grain=m[13].sample(wrap,pt.xy*.66+pt.z*.71,level(.68)).rgb-.5;
        float3 axis=normalize(float3(-.91,.41,.22));
        float3 c=mix(float3(.025,.047,.091),float3(.71,.33,.073),smoothstep(-.02,.50,-R.y));
        float line=exp(-sq((R.x+.45-.45*P)*5.6))*(.44+.56*saturate(R.y+.62));
        float line2=exp(-sq((R.y-.48)*14.));
        c+=float3(.42,.71,1.)*line*1.35+float3(1.,.82,.46)*line2*1.23;
        c+=3.2*sunColor*powr(saturate(dot(axis,R)),65.f);
        float nv=saturate(dot(-d,n));
        if(res.y==3.)c*=float3(1.35,.72,.24);
        if(res.y==4.)c*=.27;
        c*=1.+grain.r*.18;
        if(res.y==1.){
            float3 refr=refract(d,n,.415);
            float3 dispersion=.48+.41*cos(float3(.2,2.4,5.)+refr.z*8.+refr.x*7.+4.*pt.y+P*4.);
            c=mix(1.5*c,base*.33+float3(.14,.37,.68)+dispersion*.29,.58*nv);
            c+=.75*powr(1.-nv,3.f)*float3(1.,.84,.64);
            c*=.36+.79*smoothstep(.0,.13,pt.y);
        }
        base=c;
    }
    float2 contact=uv-float2(0.,ht);
    float shine=(.57+.45*Q[25].z)*exp(-abs(ht)*12.);
    if(Q[35].x>.001){
        float radius=length(floorPos);
        float ring=kickWave(radius,3.42,.064,.76,f);
        float music=.54*PULSE.z+.88*PULSE.y+.33*PULSE.w;
        float3 gem=lustre(.54+Q[46].z*.48)+float3(.53,.51,.21);
        base+=Q[35].x*gem*(ring*.87+.77*music*exp(-length(contact)*13.));
        base+=Q[35].x*(1.87*PULSE.y+.84*PULSE.z)*prismStar(contact,.0027,.294);
        shine*=1.+Q[35].x*(.38+3.24*music);
    }
    return base+float3(1.,.66,.26)*shine*(1.62*exp(-length(contact)*118.)+.25*exp(-abs(contact.y)*480.-abs(contact.x)*13.));
}
