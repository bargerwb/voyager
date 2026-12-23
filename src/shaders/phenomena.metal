// Optical effects and science illustrations. Coordinates share the perspective
// transform used for trajectories, including the off-axis lens shift.
inline float3 wind(float3 bg,float2 p,U,M){
    float3 d=camera(ray(p-Q[10].xy,f),f);
    float3 eye=Q[2].xyz;
    float b=dot(-eye,d);
    float3 tangent=eye+b*d;
    float3 n=normalize(tangent);
    float r=length(tangent)/Q[27].x;
    float2 coords=skyUV(n);
    float4 noise=m[13].sample(wrap,coords*float2(3.,2.)+float2(.002*AT,.001*AT),level(.25))-.5;
    float2 base=coords*float2(4.,6.)+noise.yz*.042;
    float t=.012*AT;
    float3 gas=m[13].sample(wrap,base*.47+float2(t,.11),level(1.)).rgb-.5;
    float q=r-.998-noise.r*.021-gas.g*.03;
    float band=exp(-abs(q)*59.)*.31+.059*exp(-abs(q)*7.);
    float waves=sin(225.*q+4.*gas.x+noise.z+AT*.4);
    float3 glow=mix(float3(.083,.37,.88),float3(.94,.42,.093),smoothstep(.0,.084,-q));
    float3 a=glow*band*(.72+gas.r+.26*noise.z+.13*waves);
    if(q<.0){
        float3 surf=normalize(eye+d*(b-Q[27].x*sqrt(max(.0f,1.-sq(r)))));
        float2 u=skyUV(surf);
        float3 ir=m[13].sample(wrap,u*float2(2,3)+float2(-.023*AT,.3),level(.0)).rgb;
        float arc=powr(abs(.2+ir.x*.8),4.f);
        a+=float3(.025,.085,.17)*arc*(.53+.75*r*r);
        float strands=powr(saturate(.5+.5*cos(200.*atan2(n.z+n.x,n.y)+.75*noise.g+r*1.5)),11.f);
        a+=float3(.36,.119,.027)*.28*strands*exp(-r*4.);
    }
    // Highlight the crossing at the actual ephemeris vector. A shallow
    // ripple marks the event in the diagram, then recedes into the current.
    float3 v=Q[22].xyz-eye;
    float rho=length(v-dot(v,d)*d);
    float dt=Q[22].w;
    float strike=exp(-sq(dt*4.0));
    float fade=smoothstep(-.08,.11,dt)*(1.-smoothstep(.18,1.52,dt));
    float3 highlight=mix(float3(1.,.58,.21),float3(.20,.84,1.0),Q[27].y);
    float wave=exp(-sq((rho-16.*dt)/(.47+.55*abs(dt))));
    a+=highlight*(strike*(3.*exp(-rho*.8)+.8*exp(-rho*.16))+.16*wave*fade);
    a+=highlight*(.92*fade*exp(-abs(q)*57.0)*exp(-rho*.105));
    if(Q[35].x>.001){
        float latitude=atan2(tangent.x,tangent.z);
        float sound=pulseBand(.5+.5*sin(2.*latitude-.32*Q[37].w),f);
        float wave1=kickWave(r,1.69,.026,.85,f);
        float wave2=wavefront(1.12-r,1.38,.013,Q[44],1.);
        float3 current=lustre(Q[38].z+.22*sound+.27*gas.r+.04*Q[37].w);
        a+=current*(.13*wave1+.084*wave2)*(.37+.73*sound);
        a+=current*band*(.48+.84*PULSE.y+.97*sound*sound);
    }
    return bg+a*Q[31].y;
}
inline float3 transition(float3 bg,float2 p,U){
    float2 u=rot(p-Q[10].xy,.28);
    float dist=length(u);
    float halo=exp(-dist*4.1)*.52+exp(-dist*22.)*1.43;
    float3 c=float3(.13,.44,1.)*halo+float3(.72,.91,1.)*exp(-dist*49.)*3.21;
    float band=abs(u.y)*1.4+.001;
    c+=float3(.82,.47,.11)*exp(-band*210.)*exp(-abs(u.x)*2.);
    float wave=abs(u.y-.13*sin(15.*u.x-AT*5.)*(.2+.8*smoothstep(.0,.95,abs(u.x))));
    float waveAlpha=smoothstep(.18,.54,P)*(1.-smoothstep(.74,1.,P));
    c+=float3(1.,.58,.19)*waveAlpha*exp(-wave*230.)*exp(-abs(u.x)*.88);
    if(Q[35].x>.001){
        float voice=kickWave(dist,2.18,.024,1.,f);
        float band=wavefront(abs(u.x),1.83,.056,Q[44],1.);
        c+=float3(.31,.83,1.53)*voice*(.08+.27*exp(-dist));
        c+=float3(1.43,.87,.44)*(band+.17*PULSE.w)*exp(-wave*28.);
    }
    return bg+c;
}
// A layered particulate medium. Sample it along a moving camera ray so the
// bright tendrils cross each other in depth as the camera passes.
inline float densityAt(float3 p,M){
    float z=floor(p.z);
    float2 a=p.xy+float2(53,137)*z;
    float2 b=a+float2(53,137);
    float u=fract(p.z);
    return mix(m[13].sample(wrap,a*.0046,level(.0)).r,m[13].sample(wrap,b*.0046,level(.0)).r,u*u*(3.-2.*u));
}
inline float3 veil(float3 bg,float2 p,U,M){
    float3 d=camera(ray(p,f),f);
    float3 pos=float3(2.2+AT*.065,.04*AT,2.5);
    float3 value=0.;
    float residual=1.;
    float jitter=rnd(floor((p+2.)*SZ.y));
    float2 slant=rot(p,.48);
    float envelope=exp(-sq((slant.y-.33*sin(slant.x*2.5+AT*.12))*.87));
    for(int i=0;i<22;i++){
        float dist=.22+(float(i)+jitter)*.185;
        float3 x=pos+d*dist;
        float lumps=densityAt(x*2.,m);
        float ribbon=densityAt(x*6.6+lumps*2.19,m);
        float fine=densityAt(x*16.+float3(lumps,ribbon,.25)*1.87,m);
        float opacity=smoothstep(.465,.84,lumps*.58+ribbon*.31+fine*.11)*.124*envelope;
        float3 plasma=mix(float3(.025,.141,.42),float3(.67,.21,.039),smoothstep(.29,.83,ribbon+.094*p.x));
        float lit=powr(saturate((fine*.25+lumps*.75)*1.34),4.f);
        value+=residual*opacity*plasma*lit;
        residual*=1.-opacity;
    }
    return mix(bg,bg*residual+value,Q[27].w);
}
