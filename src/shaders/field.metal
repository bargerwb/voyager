// Extra light in the Signal print lives in the scene's coordinate system.
// The depth buffer of the spacecraft occludes the nearer wavefronts.
inline Particle locus(float3 p,float radius,float3 value,float2 q,U){
    float3 v=eyeCoords(p-Q[2].xyz,f);
    if(v.z<=.14)return skipParticle();
    float2 center=(v.xy/(v.z*LENS)+Q[10].xy)/float2(ASP,1.);
    if(any(abs(center)>1.09))return skipParticle();
    float rr=clamp(radius,.88f,23.f);
    Particle a=screenBill(center,rr,float4(value,0.),float4(3.,0,0,0),q,f);
    a.p=float4(a.p.xy*v.z,v.z-.019,v.z);
    return a;
}
vertex Particle radiowaves(uint id[[vertex_id]],uint i[[instance_id]],U[[buffer(0)]]){
    float2 q=vertexXY(id);
    float3 h=hash3(float(i)+17.31);
    float3 seed=hash3(float(i)*.8931+.65);
    float scale=SZ.y/1080.;
    if(Q[36].x>0.){
        uint j=i>>12;
        float u=(float(i&4095)+.34*h.x)/4096.;
        float4 hit=j<5?Q[46+j]:(j==5?Q[42]:Q[43]);
        bool low=j>=5;
        float macro=Q[55].x==30.?1.:0.;
        float age=hit.x;
        float life=low?1.02:.71;
        if(age>life||hit.y<.06)return skipParticle();
        // The standard mesh feed is just under two metres above its origin.
        // Each moving filament starts at the feed and travels along the
        // boresight. The speed here is a musical scale, not a speed of light.
        float alpha=Q[36].x*hit.y*smoothstep(-.018,.05,age)*(1.-smoothstep(.21*life,life,age));
        float a=tau*u+.24*age+.53*hit.z;
        float band=pulseBand(.5+.46*sin(2.*a+.46*T),f);
        float pitch=hit.z;
        float spread=mix(1.,.44,macro);
        float tail=h.z>.48?powr((h.z-.48)/.52,1.33f):0.;
        float delay=tail*.106;
        if(age<delay)return skipParticle();
        float distance=(age-delay)*(low?6.7:6.07+1.33*pitch)*spread;
        float r=(.213+.75*distance+.21*pitch)*(1.+.019*cos(3.*a-.34*T)*band);
        r+=(.146*tail+.028)*sin(4.*a-6.4*age+pitch*4.);
        float tilt=sin(a*7.+r*.98-.73*T);
        float vibrato=sin(a*23.+r*5.1+BEAT*.95);
        float y=2.004+distance-.061*r*r;
        y+=r*(.009*tilt+.006*vibrato)*(.37+.86*band);
        float2 plane=float2(cos(a),sin(a));
        float scatter=h.z>.48?.029:.0035;
        float3 p=float3(plane.x*r,y,plane.y*r)+r*(seed-.5)*scatter;
        float d=length(p-Q[2].xyz);
        float px=clamp(SZ.y*.5/max(.1f,LENS*d),.001f,1500.f);
        float width=clamp((.008+.012*h.z)*px,2.55*scale,7.8*scale);
        float density=clamp(tau*r*px/(4096.*width),.015f,1.8f);
        float leading=powr(.5+.5*cos(a*2.+4.*pitch+age*11.),6.f);
        float intensity=(.196+.44*band+.61*leading)*alpha*density;
        intensity*=(.53+1.21*powr(.5+.5*cos(a*5.+age*16.-pitch*4.8),3.f));
        float3 amber=float3(1.26,.53,.088);
        float3 blue=float3(.083,.68,1.47);
        float3 tint=mix(blue,amber,smoothstep(.16,.78,pitch));
        if(low)tint=float3(.44,.21,1.14);
        if(h.z>.48)intensity*=.80*(1.-tail);
        intensity*=(.56+1.14*h.x)*(1.-.52*macro);
        // The core and its softer ionized wake share a trajectory. Use
        // fixed particles for the wider footprint so the bloom never boils.
        if(seed.y>.705){
            float halo=2.17+.54*seed.x;
            float ratio=min(halo,23.f/width);
            width*=ratio;
            intensity*=1.23/(ratio*ratio);
        }
        return locus(p,width,tint*intensity,q,f);
    }
    if(MODE==6){
        // Field lines leave the Sun, then curl along the edge of the wind.
        // Feature positions follow the same changing radius as the boundary.
        float j=float(i>>9),u=(float(i&511)+.35*h.z)/512.;
        float3 seed2=hash3(171.87+j);
        float latitude=(j+.5)/168.*2.-1.;
        float longitude=2.39996323*j;
        float3 dir=normalize(float3(cos(longitude)*sqrt(1.-latitude*latitude),latitude,sin(longitude)*sqrt(1.-latitude*latitude)));
        float3 side=normalize(cross(dir,float3(.12,.94,-.30)));
        float band=pulseBand(seed2.y,f);
        float bend=.42*sin(u*5.+seed2.x*tau+.27*T);
        float path=.096+u*.932;
        float r=path*Q[27].x;
        float tilt=powr(u,2.72f)*(.27*seed2.z+.084+.032*band);
        float3 axis=normalize(dir+.116*side*bend+tilt*float3(1.,.14,.23));
        float3 p=axis*r;
        p.xz=rot(p.xz,u*.46+.034*AT);
        p.yz=rot(p.yz,u*.26-.024*AT);
        p+=(h-.5)*(.11+.46*smoothstep(.63,.99,u));
        float back=dot(normalize(Q[2].xyz),axis);
        float attenuation=.24+.72*smoothstep(-.16,.88,back);
        float echo=kickWave(path,1.21,.048,1.04,f);
        float spec=powr(.5+.5*cos(tau*(u*1.72-BEAT*.71-seed2.y)),3.f);
        float energy=attenuation*Q[36].y*seed2.x*(.023+.063*spec+.30*echo)*(.28+.72*band)*smoothstep(.12,.74,u);
        energy*=1.-smoothstep(.976,1.028,path);
        float3 col=mix(float3(1.,.51,.18),float3(.076,.54,1.18),smoothstep(.23,.9,path));
        return locus(p,(1.53+1.37*h.y)*scale,col*energy,q,f);
    }
    if(MODE==5){
        // Oscillating field of the clock transition. A fine helix of light
        // threads the two opposing dipoles.
        float j=float(i>>10);
        float u=((float(i&1023)+.5*h.x)/1024.);
        float phi=tau*j/18.+.18*AT;
        float v=2.*u-1.;
        float envelope=.7+.3*cos(pi*v);
        float phase=v*15.-.85*BEAT+phi;
        float rad=(.031+.086*envelope+.021*sin(phi+v*8.))*envelope;
        float3 p=float3(v*1.97,rad*sin(phase),rad*cos(phase));
        p.xy=rot(p.xy,-.27);
        p+=.007*(seed-.5);
        float d=abs(v)*1.25;
        float echo=kickWave(d,1.61,.046,.95,f);
        float tip=wavefront(d,1.58,.023,Q[44],.91);
        float3 tint=mix(float3(.019,.21,.71),float3(.96,.54,.089),.5+.5*cos(phi+AT*.68));
        return locus(p,1.41*scale,tint*(.023+.081*echo+.12*tip)*Q[36].y*envelope,q,f);
    }
    return skipParticle();
}
