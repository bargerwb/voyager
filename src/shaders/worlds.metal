// Perspective ray intersections. The orbit pass is in physical units. The encounter
// cameras use planet radii so the framing is independent of the body size.
inline float4 rings(float r,int body,float dx,M){
    if(body==4){
        float u=(r-1.106)/1.215;
        if(u<0||u>1)return float4(0);
        float4 a=m[7].sample(edge,float2(u,.5),level(clamp(log2(8192.*dx/1.215),0.f,12.f)));
        float f=(.5+.5*sin(u*1960.+2.*sin(u*258.)))*.085;
        return float4(mix(float3(.12,.108,.098),lin(a.rgb)*2.2,.76)+.018+f*.45,saturate((a.a*.94+f*.28)*smoothstep(0.f,.01f,u)*(1.-smoothstep(.992,1.,u))));
    }
    if(body==5||body==6){
        float band=0;
        if(body==5){
            for(int i=0;i<10;i++){
                float rad=1.64+.032*i+.011*sin(4.7*i);
                float width=(i==9?.004:.0015);
                band+=min(1.f,width/max(.0001f,dx))*exp(-sq((r-rad)/max(dx,width)));
            }
            band+=.018*exp(-sq((r-1.86)*7.));
        }else{
            band=.24*exp(-sq((r-2.15)/max(.003f,dx)))+.34*exp(-sq((r-2.54)/max(.004f,dx)));
        }
        return float4(body==5?float3(.54,.64,.67):float3(.34,.39,.5),min(.88f,band));
    }
    return float4(0);
}
inline float3 atmTint(int id){
    if(id==1)return float3(.067,.32,1.);
    if(id==3)return float3(.62,.62,.72);
    if(id==4)return float3(1.,.72,.39);
    if(id==5)return float3(.23,.79,1.);
    if(id==6)return float3(.14,.34,1.);
    if(id==8)return float3(1.,.39,.09);
    return float3(0);
}
inline float3 surfaceColor(int id,float3 n,float3 d,float3 l,float2 uv,float scale,float time,float3 axis,float spin,U,M){
    float mu=dot(n,l),light=powr(max(.0f,mu),.74f);
    float facing=saturate(dot(-d,n));
    float3 air=atmTint(id);
    float3 a=float3(.36),base=float3(.0),ref=float3(0);
    float2 du=float2(.00045,.00045);
    float level8=clamp(log2(scale*1290.),0.f,8.f);
    float level4=max(level8-1.,0.);
    float4 nv=m[13].sample(wrap,uv*float2(7,4),level(level8)).rgba-.5;
    float edgeTerm=1.-facing;
    float twilight=smoothstep(-.17,.15,mu);
    if(id==1){
        float3 land=m[1].sample(wrap,uv,level(level8)).rgb;
        a=lin(land)*1.55;
        float water=smoothstep(.035,.16,land.b-land.r);
        a=mix(a,float3(.004,.032,.097)+a*.24,water);
        float2 cuv=uv+float2(.00043*time+.0568,.006)+nv.rg*.00052;
        float cloud=m[3].sample(wrap,cuv,level(level8)).r;
        float2 luv=sphereUV(normalize(n+l*.0045/max(.3f,mu)),axis,spin)-uv;
        float cs=m[3].sample(wrap,cuv+luv,level(level8+.45)).r;
        float3 fills=lin(m[2].sample(wrap,uv,level(level8)).rgb);
        base=fills*float3(2.1,1.12,.73)*(1.-smoothstep(-.28,.01,mu))*(1.-cloud*.75);
        float glint=powr(saturate(dot(reflect(d,n),l)),118.f);
        a*=1.-.58*cs;
        a+=water*glint*float3(1.3,.93,.58);
        float cloudMass=smoothstep(.055,.945,cloud+nv.b*.027);
        a=mix(a,float3(.93,1.,1.03)*(.53+.60*cloud+.4*(cloud-cs)),cloudMass);
        ref+=float3(1.,.49,.144)*exp(-sq((mu-.05)*16.))*(.014+.144*edgeTerm+.087*cloud);
        ref+=air*(.055+.27*powr(edgeTerm,1.72f))*twilight;
        ref+=float3(.17,.47,.98)*exp(-sq(mu/.115))*powr(edgeTerm,4.f)*.84;
    }
    if(id==2||id==7){
        float3 terrain=id==2?m[4].sample(wrap,uv,level(level8)).rgb:m[10].sample(wrap,uv,level(level4)).rgb;
        float u=id==2?m[4].sample(wrap,uv+du,level(level8)).r:m[10].sample(wrap,uv+du,level(level4)).r;
        float relief=clamp((terrain.r-u)*2.+nv.y*.09,-.36f,.37f);
        light=powr(saturate(mu+relief*.38),.58f);
        a=lin(terrain)*(id==2?1.38:1.20)*(1.+relief);
        if(id==7){
            a*=float3(1.1,.98,.98);
            float darkness=1.-smoothstep(.05,.22,lum(a));
            a*=1.+(.11*nv.b+.071*nv.r-.09*darkness);
        }
        base+=float3(.09,.105,.16)*(.08+.21*edgeTerm)*a;
    }
    if(id==9){
        // USGS Voyager mosaic. Keep the mapped face in the illuminated crescent.
        float3 frost=m[19].sample(edge,uv,level(max(.0f,level4-1.))).rgb;
        float mapped=smoothstep(.001,.15,lum(frost));
        a=mix(float3(.18,.166,.158),lin(frost),mapped)*float3(.94,1.,1.19);
        a*=.94+.10*nv.y;
        light=powr(saturate(mu),.68f);
        base+=a*float3(.007,.015,.039);
        ref+=float3(.08,.17,.25)*powr(edgeTerm,6.f)*twilight;
    }
    if(id>=3&&id<=6){
        float2 auv=uv;
        float shear=sin(uv.y*62.+sin(uv.y*97.)*1.14);
        auv.x+=.00035*shear*time;
        float2 flow=auv*float2(3.2,10.);
        float4 band=m[13].sample(wrap,flow-float2(time*.011,0),level(level8+.6))-.5;
        float4 tuft=m[13].sample(wrap,flow*float2(3.,2.)+.042*band.xy+float2(time*.008,0),level(level8+1.35))-.5;
        auv+=float2(band.r+tuft.x*.32,band.g+tuft.r*.33)*(id==3?.0019:.00076);
        if(id==3){
            a=lin(m[5].sample(wrap,auv,level(level4)).rgb);
            // JunoCam cloud detail, registered to the storm centroid in the wider map.
            float2 delta=fract(uv-float2(.366,.611)+.5)-.5;
            float2 stormUV=delta/float2(.151,.105)+float2(.795,.574);
            float stormR=length(delta/float2(.029,.035));
            float2 center=float2(.795,.574);
            float spinFactor=exp(-sq(stormR))*.104*time;
            if(SIGNAL&&Q[55].x==11.){
                spinFactor+=.197*time*exp(-sq(stormR*1.37));
                spinFactor+=.032*sin(5.8*stormR-1.43*BEAT)*exp(-sq(stormR*.71));
            }
            stormUV=center+rot((stormUV-center)*float2(1.,.62),spinFactor)/float2(1.,.62);
            stormUV+=float2(band.r+tuft.x*.23,band.g+tuft.r*.25)*.0041;
            float2 feather=smoothstep(float2(.006),float2(.113,.207),min(stormUV,1.-stormUV));
            float3 patch=lin(m[18].sample(edge,stormUV,level(max(0.f,level4+.7))).rgb);
            float mask=feather.x*feather.y;
            a=mix(a,patch*float3(1.18,1.13,1.03)+float3(.038,.023,.019),mask*.92);
            a=mix(float3(lum(a)),a,1.33)*float3(1.31,1.11,1.);
            a*=1.+.098*band.y+.076*tuft.r+.041*nv.b;
        }
        if(id==4){
            a=lin(m[6].sample(wrap,auv,level(level4)).rgb)*float3(1.12,1.03,.92);
            a*=1.+.037*band.x+.04*tuft.r+.019*sin(uv.y*860.);
        }
        if(id==5){
            a=lin(m[8].sample(wrap,auv,level(max(.0f,level4-1.))).rgb)*float3(.54,.97,1.);
            a*=.93+.027*band.y+.016*tuft.x+.046*sin(uv.y*122.);
        }
        if(id==6){
            a=lin(m[9].sample(wrap,auv,level(max(.0f,level4-1.))).rgb);
            a=mix(a,float3(.08,.28,.53)*(.63+band.r*.1),.23);
            a*=1.16+.135*band.x+.081*tuft.g+.058*sin(uv.y*219.+band.x*.84);
            float cirrus=sin(auv.y*83.+sin(auv.x*28.+time*.018)+band.x*.81)+.39*tuft.r;
            float ridge=smoothstep(1.016,1.19,cirrus)*smoothstep(.02,.4,band.g+.22);
            a+=float3(.53,.79,1.)*ridge*(.21+.56*smoothstep(.01,.41,band.r));
            a+=float3(.024,.036,.05)*tuft.x;
        }
        light*=.65+.35*facing;
        base+=a*.004;
    }
    if(id==8){
        a=float3(.894,.38,.09)*(.72+.096*sin(18.*uv.y)+nv.r*.05);
        ref+=float3(.19,.39,1.)*powr(edgeTerm,5.f)*twilight;
        light=powr(saturate(.21+mu*.79),.72f);
    }
    base+=a*float3(.0035,.005,.0095);
    float glow=powr(edgeTerm,3.7f)*smoothstep(-.20,.39,mu);
    return max(float3(0),base+a*light*float3(1.09,1.015,.985)+ref+air*(.24*glow+.295*powr(edgeTerm,9.f)*twilight));
}
inline float3 planet(float3 bg,float3 d,float4 body,float4 pole,float4 illumination,float4 extra,U,M){
    int id=int(illumination.w);
    if(id<=0)return bg;
    float3 c=body.xyz;
    float radius=body.w;
    float3 l=illumination.xyz,axis=pole.xyz;
    float2 h=hit(d,c,radius);
    float3 delta=d*dot(c,d)-c;
    float limb=length(delta)/radius-1.;
    float3 closest=normalize(delta+float3(1.e-8));
    float phase=dot(closest,l);
    float width=max(.0002f,2.*LENS*length(c)/radius/SZ.y);
    float rayDist=1.e8;
    bool hasRings=(id==4&&MODE!=8)||id==5||id==6;
    if(h.x>0&&h.y>-.00002*radius*radius){
        rayDist=h.x;
        float3 n=normalize(h.x*d-c);
        float2 uv=sphereUV(n,axis,pole.w);
        float3 col=surfaceColor(id,n,d,l,uv,width/max(.24f,-dot(d,n)),AT,axis,pole.w,f,m);
        if(SIGNAL&&id>=3&&id<=6){
            col=stormLight(col,uv,n,l,id,f,m);
        }else if(Q[35].x>.0001&&id>=3&&id<=6){
            // Chromatic liquid contours are evaluated in geographic space.
            float t=Q[37].w, br=lum(col);
            float2 wind=uv*float2(6.,11.);
            wind.x+=.107*sin(uv.y*36.+.23*t)+.027*t;
            float3 body=m[13].sample(wrap,wind,level(1.)).xyz-.5;
            float wave=uv.y*23.+uv.x*3.+.23*sin(t*.5+uv.y*68.)+.39*body.z;
            float ripple=sin(wave*tau+br*9.-1.35*t);
            float contour=(.033/(.033+sq(ripple)));
            float phase=Q[38].z+br*.41+.29*body.g+.168*wave+.049*t;
            float3 sheen=lustre(phase);
            float3 sky=lustre(phase-.31);
            float shadow=smoothstep(.003,.081,br);
            float3 skin=col*(.32+sheen*1.25)+br*sky*.14+(.026+.068*contour)*shadow*sheen;
            col=mix(col,skin,.61*Q[35].x*Q[35].y);
        }
        if(MODE==7&&id==7){
            float2 land=(uv-float2(Q[33].w,Q[34].w))*float2(10840.,5723.);
            float distance=length(land);
            float4 fault=m[13].sample(wrap,land*.003,level(1.))-.5;
            float r0=length((land-float2(1.9,-3.65)+.62*fault.ga)/float2(7.5,5.0));
            float dRing=abs(r0-.94);
            float glow=exp(-distance*.143);
            float line=abs(land.y-.44*land.x-.53*sin(land.x*1.7)-.34*fault.r);
            col*=1.-.79*(1.-smoothstep(.92,1.33,r0));
            col+=float3(1.,.22,.014)*(.18*exp(-dRing*5.)+.76*glow+.68*exp(-line*.95)*glow);
        }
        if(!SIGNAL&&Q[35].x>.001&&id>=3&&id<=6&&MODE!=4){
            float pwr=kickWave((1.+limb),2.25,.043,.54,f);
            float glint=wavefront(1.+limb,1.57,.018,Q[44],.84);
            float3 signalTint=lustre(Q[38].z+.22*uv.y+.14*sin(Q[37].w));
            col+=Q[35].x*signalTint*(pwr*.16+.09*glint)*(.21+.74*saturate(dot(n,l)));
        }
        float k=dot(l,axis);
        if(hasRings&&abs(k)>.0001){
            float t=-dot(n,axis)/k;
            if(t>0){
                float4 s=rings(length(n+t*l),id,.0017,m);
                col*=1.-s.a*float3(.86,.81,.74);
            }
        }
        if(extra.w>0.){
            float3 v=extra.xyz-n;
            float dist=length(v-l*max(0.f,dot(v,l)));
            col*=.10+.90*smoothstep(extra.w*.76,extra.w*1.10,dist);
        }
        bg=mix(bg,col*Q[20].x,smoothstep(.0,width*.64,-limb));
    }
    float thickness=(id==8?.042:id==1?.011:.0064)*max(.01f,Q[20].y);
    float horizon=exp(-max(0.f,limb)*2.38/thickness)*exp(min(.0f,limb)*.75/thickness);
    float3 atmo=atmTint(id);
    float twilight=smoothstep(-.26,.24,phase)*(.53+.72*saturate(phase));
    bg+=atmo*horizon*twilight*Q[20].x*(id==1?.93:.54);
    if(SIGNAL){
        bg+=polarCurtain(d,c,radius,axis,pole.w,l,id,limb,f,m);
    }else if(Q[35].x>.001&&MODE!=4&&MODE!=7&&limb>-.14&&limb<.67){
        // A thin auroral curtain traces the visible limb of each world.
        float th=atan2(closest.y,closest.x);
        float strength=pulseBand(.5+.5*cos(4.*th+Q[37].w*.37),f);
        float u2=abs(limb-.022-.012*strength);
        float3 veil=lustre(Q[38].z+.11*strength+.23*sin(th*4.+Q[37].w*.58));
        float strands=powr(.5+.5*cos(448.*th+3.7*sin(th*41.)+limb*9.),3.f);
        float activity=exp(-u2/(.007+.086*strength))*(.23+.77*strength);
        float fibre=packet(u2,.003+.006*strength)*.096+.071*strands*activity;
        float crest=kickWave(limb+.048,.85,.012,.77,f);
        float rad=.12+.81*strength*strength;
        float wink=PULSE.y*powr(.5+.5*cos(4.*th+Q[44].z*tau),16.f);
        float quiet=(Q[55].x==33.?(.53-.40*P):1.);
        bg+=Q[35].x*quiet*veil*((.074+.14*rad)*crest+fibre*rad+.49*wink*activity);
    }
    if(id==1){
        bg+=float3(.23,.42,1.)*.094*exp(-abs(limb)*25.)*twilight;
        bg+=float3(.93,.34,.095)*.29*exp(-abs(limb)*136.)*exp(-sq(phase*6.));
    }
    if(hasRings&&abs(dot(d,axis))>.000001){
        float t=dot(c,axis)/dot(d,axis);
        float3 q=(t*d-c)/radius;
        float radial=length(q);
        if(t>0&&t<rayDist&&radial>1.065&&radial<2.82){
            float dd=max(.00004f,2.*LENS*t/radius/SZ.y);
            float incidence=max(.014f,abs(dot(d,axis)));
            float4 ring=rings(radial,id,dd*min(10.f,.52/incidence),m);
            float shadow=dot(q,l)<0?smoothstep(.98,1.02,length(q-l*dot(q,l))):1.;
            float forward=powr(saturate(dot(l,d)),6.f);
            float lit=dot(d,axis)*dot(l,axis)<0?.93:.34;
            float3 dust=m[13].sample(wrap,float2(radial*2.9,atan2(q.x,q.z)*.21+AT*.001),level(1.)).rgb;
            float3 albedo=(ring.rgb*(.98+dust.g*.052)+.056)*(lit+forward*.84);
            albedo*=mix(float3(.042,.066,.12),float3(1.16,1.08,.97),shadow);
            if(Q[35].x>.0001){
                float phase=radial*3.87-.24*Q[37].w+.39*ring.a;
                float3 foil=lustre(phase+.19*sin(radial*14.+Q[37].w));
                float ripple=kickWave(radial-1.08,2.66,.054,.66,f);
                float response=wavefront(2.34-radial,1.94,.017,Q[44],.84);
                float pick=pulseBand((radial-1.)*.76,f);
                float3 opal=albedo*(.21+1.31*foil)+foil*.049;
                opal+=ripple*(.72+.77*pick)*(float3(.99,.78,.44)+foil*.84);
                opal+=response*float3(.81,.98,1.78);
                opal+=foil*(.27+.21*sin(68.*radial))*pick*pick*.42;
                if(SIGNAL){
                    float3 blue=float3(.08,.48,1.16);
                    float3 gold=float3(1.24,.72,.23);
                    float3 overtone=mix(blue,gold,smoothstep(.25,.82,pick));
                    float tide=.5+.5*cos(11.86*radial-.81*Q[37].w);
                    float3 plate=albedo*(.62+.53*foil);
                    plate+=ripple*(.39+.67*tide)*(gold+.29*overtone);
                    plate+=blue*response*(.39+.81*pick);
                    plate+=pick*pick*overtone*(.14+.23*tide)*(.56+.44*sin(87.*radial));
                    albedo=mix(albedo,plate*mix(.41,1.,shadow),Q[35].y);
                }else albedo=mix(albedo,opal*mix(.31,1.,shadow),Q[35].x*.85);
            }
            float opacity=1.-powr(saturate(1.-ring.a),min(4.f,.55/incidence+.52));
            bg=mix(bg,albedo*Q[20].x,opacity);
        }
    }
    return bg;
}
