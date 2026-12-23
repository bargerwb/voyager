// Instanced ribbons and illuminated particulate volumes.
struct Route {float4 a,b,style;};
struct Particle {
    float4 p[[position]];
    float2 uv;
    float4 col;
    float4 param[[flat]];
};
inline Particle skipParticle(){return Particle{float4(3.,3.,.5,1.),float2(0.),float4(0.),float4(0.)};}
inline float4 project(float3 pt,U){
    float3 view=eyeCoords(pt-Q[2].xyz,f);
    return float4((view.xy/(max(.001f,view.z)*LENS)+Q[10].xy)/float2(ASP,1.),view.z,1.);
}
inline float2 vertexXY(uint i){
    return float2((i==1||i==4||i==5)?1.:-1.,(i==2||i==3||i==5)?1.:-1.);
}
inline Particle screenBill(float2 p,float size,float4 c,float4 arg,float2 q,U){
    return Particle{float4(p+q*size*2./SZ,.5,1.),q,c,arg};
}
inline Particle routeFX(float2 q,uint k,U,device const Route *paths){
    Route t=paths[uint(Q[28].y)+k];
    float3 start=t.a.xyz,end=t.b.xyz;
    int type=int(t.style.x),branch=int(t.style.z);
    float time=Q[28].z;
    float3 tint=branch==0?float3(1.,.49,.125):float3(.115,.74,1.);
    float width=t.style.y*SZ.y/1080.;
    float power=t.style.w*Q[28].w;
    if(type==0||type==1){
        float td=max(.00001f,t.b.w-t.a.w);
        if(type==1){
            if(t.a.w>=time)return skipParticle();
            end=mix(start,end,saturate((time-t.a.w)/td));
            power*=.34+1.05*exp(-max(.0f,time-t.a.w)*Q[27].z);
            if(Q[35].x>.001){
                float trackAge=(time-t.a.w)*Q[27].z;
                float v=kickWave(trackAge,1.99,.092,.89,f);
                float ripple=wavefront(trackAge,2.82,.07,Q[44],1.21);
                tint+=float3(.92,1.,1.15)*v+.37*lustre(Q[38].z+.21*trackAge)*ripple;
                power*=1.+1.26*v+.47*ripple;
                width*=1.+.73*v+.39*ripple;
            }
        }else{
            tint=float3(.15,.26,.47);
            power*=.72+.24*sin(branch*1.12);
            if(SIGNAL&&Q[31].w>0.){
                float angle=atan2(start.z,start.x);
                float energy=pulseBand(.09+.19*branch,f);
                float catchUp=powr(.5+.5*cos(angle-.48*BEAT-branch*1.9),14.f);
                float3 sheen=mix(float3(.064,.27,.65),float3(1.,.61,.23),energy);
                tint=mix(tint,sheen,.42);
                width*=1.44+.34*energy;
                power*=1.5+(.21+.79*energy)*catchUp*6.1;
            }
        }
        float4 a=project(start,f),b=project(end,f);
        if(min(a.z,b.z)<.001)return skipParticle();
        float2 tangent=(b.xy-a.xy)*SZ;
        float len=length(tangent);
        if(len<.00001)return skipParticle();
        tangent/=len;
        float2 xy=mix(a.xy,b.xy,.5+.5*q.x);
        float2 side=float2(-tangent.y,tangent.x);
        float w=max(.8f,width)*(type==1?3.25:1.9);
        xy+=(side*q.y*w+tangent*q.x*.29)*2./SZ;
        return Particle{float4(xy,.5,1.),q,float4(tint*power,0),float4(1.,mix(a.z,b.z,.5),float(type),0.)};
    }
    if(type==2){
        if(Q[31].w>0.)return skipParticle();
        start=Q[branch==2?13:branch==3?21:22+branch].xyz;
        tint=branch==0?float3(.19,.56,1.):branch==1?float3(.97,.56,.29):branch==2?float3(1.,.79,.45):branch==3?float3(.12,.83,.93):float3(.13,.41,1.);
    }
    if(type==3){
        start=Q[29+branch].xyz;
        if(Q[35].x>.001){
            float hit=branch==0?PULSE.x:PULSE.y+.51*PULSE.z;
            power*=1.+1.66*hit;width*=1.+1.58*hit;
        }
    }
    if(type==4){tint=sunColor;power*=3.;}
    if(SIGNAL&&type==2){
        float bell=noteGlow(Q[46],.0,.090)*exp(-sq((Q[46].z-.15*branch)/.31));
        width*=1.+1.56*bell;power*=1.+1.73*bell;
    }
    float4 a=project(start,f);
    if(a.z<=0.)return skipParticle();
    return screenBill(a.xy,max(width,1.f)*8.,float4(tint*power,0.),float4(2.,a.z,float(type),0.),q,f);
}
vertex Particle billboards(uint id[[vertex_id]],uint k[[instance_id]],U[[buffer(0)]],device const Route *paths[[buffer(1)]]){
    float2 q=vertexXY(id);
    uint maxTrail=uint(Q[31].x);
    if(k<maxTrail)return routeFX(q,k,f,paths);
    k-=maxTrail;
    float3 h=hash3(float(k)+14.182),r=hash3(float(k)+98.202);
    float3 seed=hash3(float(k)*.7313+59.32);
    float kx=SZ.y/1080.;
    if(MODE==5){
        // Stylized radiating wavefronts around the photon transition.
        float az=tau*h.x,co=h.y*2.-1.,sn=sqrt(1.-co*co);
        float3 v=float3(sn*cos(az),co,sn*sin(az));
        float rad=.66*powr(max(.0001f,h.z),1.84f);
        float3 hue=mix(float3(.085,.39,1.),float3(.53,.89,1.),seed.y);
        float op=.17;
        if(r.z>.74){
            rad=fract((float(k%8)+AT*.80)/8.)*1.68+.18;
            v.y*=.23;
            v.xy=rot(v.xy,.44*sin(AT*.42));
            hue=float3(1.,.48,.105);
            op=.27*(1.-smoothstep(.83,1.86,rad));
        }
        float3 pt=rad*v;
        pt.xz=rot(pt.xz,AT*.35/(.38+rad));
        pt.xy=rot(pt.xy,AT*.12);
        float4 z=project(pt,f);
        if(z.z<=.01)return skipParticle();
        return screenBill(z.xy,(1.+r.y*2.)*kx,float4(hue*op*(.3+r.x)*Q[28].w,0.),float4(3.,0,0,0),q,f);
    }
    if(MODE==7){
        // Deposit a ballistic umbrella around one fixed body coordinate.
        // Angular distance and altitude follow a time-compressed flight.
        float3 normal=Q[32].xyz;
        bool jet=k%5u==1u;
        float pitch=jet?.015+.148*h.z:powr(.014+.98*h.z,.98f)*.986;
        float v=cos(pitch),w=sin(pitch);
        float elapsed=T-76.22615;
        float age=fract(h.x+elapsed*(.089+.005*r.z)/v);
        float phi=tau*h.y+.16*sin(tau*seed.x);
        float3 dir=Q[33].xyz*cos(phi)+Q[34].xyz*sin(phi);
        float petal=.49+.33*sin(phi*7.+.58)+.18*sin(phi*13.+.47);
        float head=Q[32].w*mix(.78,.997,.26*r.x+.39*petal+.35*seed.z);
        float height=4.*head*v*v*age*(1.-age);
        float range=4.*head*v*w*age;
        if(!jet){
            // Constrain the near-vent flow. The suspended grains spread
            // laterally until the plume becomes optically thin.
            range*=.51+.68*smoothstep(.13,.58,age);
        }
        float3 path=(normal*cos(range)+dir*sin(range))*(1.+height);
        float2 vent=(r.yz-.5)*float2(.0023,.0010);
        path+=Q[33].xyz*vent.x+Q[34].xyz*(vent.y+.46*vent.x);
        float3 p=Q[17].xyz+path*Q[17].w;
        float blocked=dot(p,path);
        if(blocked>0.&&length(cross(p,normalize(Q[17].xyz)))<Q[17].w*length(p)/length(Q[17].xyz))return skipParticle();
        float2 center=p.xy/p.z/LENS/float2(ASP,1.);
        float curl=.63+.37*sin(phi*13.+seed.x+pitch*9.+age*8.8+.27*T);
        float shaft=jet?(.70+1.68*(1.-smoothstep(.12,.31,age))):
            mix(.074,1.26,smoothstep(.31,.51,age));
        float dust=(1.-smoothstep(.42,.84,age))*(jet?1.:.53+.87*petal);
        float disc=mix(1.64,5.86,r.z)*mix(1.,2.7,Q[27].w)*(.41+.88*smoothstep(.0,.38,age));
        float3 shade=mix(float3(1.,.44,.105),float3(.21,.60,1.0),smoothstep(.0,.22,age));
        shade=mix(shade,float3(.67,.855,.96),.58*smoothstep(.16,.37,age));
        float power=.012*dust*curl*shaft*(.56+r.x)*Q[28].w*(jet?.37:.47+.73*w);
        power*=.49+.51*smoothstep(.0,.97,h.z);
        power*=.53+.47*smoothstep(.0,.20,age);
        power*=.98+.42*smoothstep(.0,.15,age)-.40*smoothstep(.24,.39,age);
        power*=1.+(jet?.32:.04)*sin(elapsed*2.85-24.*age+phi*.3);
        if(jet)shade+=float3(1.64,.41,.052)*exp(-age*14.);
        return screenBill(center,disc*kx,float4(shade*power,0.),float4(3.,0,0,0),q,f);
    }
    if(MODE==11){
        float age=fract(h.x+AT*(.19+.085*r.x));
        float phi=tau*h.y;
        float spread=.23+h.z*h.z*.77;
        float3 pt=0.;
        float3 tint=0.;
        float power=.0,size=.0;
        bool splash=(k%5u==0);
        if(splash){
            float height=.055+1.61*powr(r.z,3.4f);
            pt.y=height*4.*age*(1.-age);
            pt.xz=float2(cos(phi),sin(phi))*(.2+3.35*age*spread);
            pt.z+=pt.x*.45;
            tint=mix(float3(1.,.84,.24),float3(1.,.047,.009),saturate(.16+age*1.26));
            power=(.29+3.*r.y*r.y)*(.98-smoothstep(.04,.97,age));
            size=.007+.029*powr(seed.y,2.5f);
        }else{
            float z=age*31.;
            float jet=.31+z*(.13+.28*spread);
            pt=float3(cos(phi)*jet*spread,z,sin(phi)*jet*spread);
            pt.x+=(r.z-.5)*1.54+.164*z*sin(.48*z+.33*AT)*spread;
            pt.z+=pt.x*.48;
            tint=mix(float3(1.,.16,.023),float3(.48,.58,.68),smoothstep(.0,6.4,z));
            tint=mix(tint,float3(.225,.456,.84),smoothstep(5.,26.,z));
            float streak=.61+.39*sin(phi*8.+spread*6.+z*.5);
            power=.010*streak*(.17+.84*seed.z)*(.52+1.6*exp(-z*.8))*(1.-smoothstep(22.,31.,z));
            size=(.061+.15*r.y+.029*z);
        }
        float3 a=eyeCoords(pt-Q[2].xyz,f);
        if(a.z<=.45)return skipParticle();
        float px=clamp(size*SZ.y*.5/LENS/a.z,.63,124.*kx);
        float2 coord=(a.xy/(a.z*LENS)+Q[10].xy)/float2(ASP,1.);
        if(any(abs(coord)>1.+2.*px/SZ))return skipParticle();
        Particle part=screenBill(coord,px,float4(tint*max(.0f,power),0.),float4(3.,0,0,0),q,f);
        part.p=float4(part.p.xy*a.z,a.z-.019,a.z);
        return part;
    }
    if(MODE==8){
        // Edge-on ring study. Perspective sorting is far to near.
        float u=float(k)/Q[28].x;
        float z=.26+15.*sq(1.-u);
        float x=(fract(h.x+AT*(.0061+.0015*h.z)+z*.013)-.5)*24.;
        float y=(h.y-.5)*.158+sin(x*.47+z*1.1)*.012;
        float3 center=float3(x,y-Q[27].x,z);
        center.yz=rot(center.yz,Q[27].y);center.xy=rot(center.xy,Q[27].z);
        float radius=.0018+.036*powr(r.y,16.f);
        float size=clamp(radius*SZ.y*.5/LENS/center.z,.61f,290.f*kx);
        float2 pos=center.xy/(center.z*LENS)/float2(ASP,1.);
        if(any(abs(pos)>1.+2.*size/SZ))return skipParticle();
        float3 col=mix(float3(.39,.56,.83),float3(1.,.84,.65),r.x);
        return screenBill(pos,size,float4(col*(.32+seed.z*.61),1.),float4(4.,h.z,seed.y,size),q,f);
    }
    if(MODE==6){
        float a=tau*h.x,z=h.y*2.-1.,xy=sqrt(1.-z*z);
        float3 dir=float3(xy*cos(a),z,xy*sin(a));
        float s=fract(h.z+AT*.055*(.93+r.x*.17));
        float3 pt=dir*(s*Q[27].x);
        float energy=.074*smoothstep(.0,.1,s)*(1.-smoothstep(.90,1.,s));
        float3 col=mix(float3(1.,.34,.10),float3(1.,.74,.39),s);
        if(seed.x>.66){
            float radius=Q[27].x+2.5*(r.x-.5)+1.6*sin(6.*a+3.*z+T*.23);
            pt=dir*radius;
            col=mix(float3(.04,.13,.39),float3(.16,.58,.94),r.y);
            energy=.069;
        }else if(seed.x>.40){
            pt=(r-.5)*369.+float3(0.,0.,38.)*sin(AT*.21);
            if(length(pt)<Q[27].x+1.)return skipParticle();
            energy=.09;
            col=float3(.13,.62,.97);
        }
        float4 zc=project(pt,f);
        if(zc.z<.1)return skipParticle();
        float radius=clamp((.86+r.z*1.8)*kx*231./zc.z,.75f,kx*10.);
        return screenBill(zc.xy,radius,float4(col*energy*Q[31].y,0.),float4(3.,0,0,0),q,f);
    }
    return skipParticle();
}
fragment float4 particle(Particle a[[stage_in]],U[[buffer(0)]],Maps m[[texture(0)]]){
    int k=int(a.param.x);float2 q=a.uv;float r2=dot(q,q);
    if(k<=2&&Q[31].z>0.){
        float3 d=ray(screen(a.p.xy,f),f);
        float2 bs=hit(d,Q[14].xyz,Q[14].w);
        if(bs.y>0.&&a.param.y>bs.x)discard_fragment();
    }
    if(k==1)return a.col*(.87*exp(-sq(q.y*4.3))+.13*exp(-sq(q.y*1.4)));
    if(r2>1.)discard_fragment();
    if(k==2){
        float e=3.7*exp(-r2*130.)+.68*exp(-r2*22.)+.10*exp(-r2*4.);
        return a.col*e;
    }
    if(k==4){
        // A bounded ray through a tumbling chunk of ring ice. Intersect
        // asymmetric crystal faces and a rounded ellipsoid, then shade
        // the actual 3D hit with granular frost, internal scatter and facets.
        float2 seed=a.param.yz;
        float angle=seed.x*tau+AT*(seed.y-.54)*.46;
        float stretch=1.+.66*seed.y;
        float2 xy=rot(q,angle)*float2(1.04,stretch);
        float lod=clamp(log2(104./max(1.f,a.param.w)),0.f,7.f);
        float3 rough=m[13].sample(wrap,xy*.043+seed,level(lod)).rgb-.5;
        xy+=rough.xy*.128;
        float r=.955+.069*rough.z;
        float k2=r*r-dot(xy,xy);
        if(k2<=-.01)discard_fragment();
        float start=sqrt(max(0.f,k2)),stop=-start;
        float3 norm=normalize(float3(xy,start)+float3(0.,0.,1.e-6));
        float a1=seed.y*5.6+AT*(.095+.14*seed.x);
        float a2=seed.x*3.1-AT*(.073+.088*seed.y);
        float zmin=stop,zmax=start;
        if(a.param.w>5.){
            for(int i=0;i<6;i++){
                float3 axis=(i==0?float3(1,0,0):i==1?float3(0,1,0):i==2?float3(0,0,1):
                    i==3?float3(.7071,.7071,0):i==4?float3(-.57735,.57735,.57735):float3(0,-.7071,.7071));
                axis.yz=rot(axis.yz,a1);axis.xz=rot(axis.xz,a2);
                if(axis.z<0.)axis=-axis;
                float nz=max(.00001f,axis.z);
                float offset=dot(axis.xy,xy);
                float hi=.64+.32*fract(seed.x*4.89+seed.y*7.2+float(i)*.431);
                float lo=.62+.37*fract(seed.x*8.61+seed.y*7.15+float(i)*.618);
                float farHit=(-lo-offset)/nz,nearHit=(hi-offset)/nz;
                zmin=max(zmin,farHit);
                if(nearHit<zmax){zmax=nearHit;norm=axis;}
            }
        }
        float path=zmax-zmin;
        if(path<=-.005)discard_fragment();
        float alpha=smoothstep(.0,.84,min(path*1.38,k2)*max(1.f,a.param.w));
        float3 point=float3(xy,zmax);
        point.xz=rot(point.xz,-a2);point.yz=rot(point.yz,-a1);
        float2 uv=(point.xy+point.z*float2(.37,-.66));
        float4 grain=m[13].sample(wrap,uv*.05+seed,level(lod))-.5;
        float4 fine=m[13].sample(wrap,uv*.195-seed,level(lod+1.1))-.5;
        float3 n=normalize(mix(norm,normalize(float3(xy,start)),.32)+.82*grain.xyz+.52*fine.yzw+.23*rough);
        n.xy=rot(n.xy*float2(1.04,stretch),-angle);
        n=normalize(n);
        float3 sun=normalize(float3(-.83,.48,.055));
        float nl=dot(n,sun),lit=powr(saturate(.085+nl*.915),.78f);
        float glint=powr(saturate(dot(n,normalize(sun+float3(0,0,1)))),60.f);
        float porous=.71-.98*abs(fine.x)+.76*grain.a+.46*rough.x;
        float3 c=a.col.rgb*(.83+.34*porous)*(.023+.96*lit);
        c+=float3(.074,.113,.175)*(.35+.65*grain.y)*saturate(.6-.43*nl);
        c+=float3(.31,.69,1.)*.24*exp(-2.7*path)*saturate(.53+.45*nl);
        c+=float3(1.,.85,.64)*(glint*(.29+.98*Q[25].z)+.14*powr(saturate(1.-n.z),5.f)*lit);
        if(Q[35].x>.0001){
            // Different fragments catch successive metallic ticks.
            float3 blue=lustre(.48+seed.x*.34)+float3(.46,.67,.96);
            float3 pink=lustre(.92-seed.y*.34)+float3(1.,.59,.41);
            float hats=PULSE.z*exp(-sq((seed.y-Q[45].z)*5.2));
            float high=PULSE.w*exp(-sq((seed.x-Q[46].z)*6.11));
            float rim=powr(saturate(1.-n.z),3.9f);
            float slice=packet(n.y-.28+.25*seed.x,.13);
            float flare=hats*(.21*slice+.8*rim+.86*glint);
            c+=blue*flare+pink*high*(.11*slice+.45*rim+glint);
            c+=.32*blue*packet(dot(n,sun)-.46,.095)*PULSE.x;
        }
        return float4(c*alpha,alpha);
    }
    return a.col*exp(-r2*5.6);
}
