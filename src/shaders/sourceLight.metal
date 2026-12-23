// Signal. White and warm metal keep their own colour. Emission traces the
// instrument or surface that produces it. Nothing here resamples the plate.
inline float3 alloy(float3 col,float3 world,float3 n,float3 v,float3 R,float dish,float metal,float shadow,float edgeLight,float radius,float ang,U) {
    float time=Q[37].w;
    float nv=saturate(dot(n,v));
    float score=Q[35].x;
    float3 sun=float3(1.34,.65,.18);
    float3 cold=float3(.077,.53,1.32);
    float3 nacre=.49*lustre(.52+.21*R.x-.11*R.y+.046*time)+.48*float3(.91,.87,.73);
    float sweep=sin(.72*time+R.y*2.11);
    float3 pearl=mix(cold,float3(.69,.22,1.1),.46+.4*sweep);
    float reflected=.46+.54*powr(1.-nv,1.8f);
    float coat=Q[35].y*(.19+.35*reflected);
    col*=mix(float3(1.),.45+nacre,coat);
    col+=pearl*edgeLight*Q[35].y*(.042+.084*PULSE.z);
    if(dish>.5){
        float closeup=Q[55].x==30.?1.:0.;
        col*=mix(float3(.91,.93,.96),float3(.32,.41,.54),closeup);
        float pulse=kickWave(radius,4.60,.084,.56,f);
        float rim=packet(radius-1.872,.031);
        float spokes=powr(.5+.5*cos(16.*ang),16.f);
        float t=pulseBand(.5+.495*cos(ang-.16*time),f);
        float3 rimDye=mix(float3(.19,.78,1.33),float3(1.12,.58,.14),t);
        col+=rimDye*(rim+.13*spokes)*(.031+.33*t+.63*pulse);
        col+=pulse*(sun*.67+.21)*(.24+.51*t+.74*spokes);
        // A note travels from the transducer out over the parabolic face.
        float3 tint=0.;
        for(int k=0;k<4;++k){
            float4 note=Q[46+k];
            float tone=note.z;
            float a=ang-tone*4.86-.36*note.w;
            float beam=exp(-5.*(1.-cos(a)));
            float w=wavefront(radius,5.41+.46*tone,.134,note,.49);
            float trail=packet(radius-.23-1.43*tone,.16)*noteGlow(note,.0,.103);
            float3 hue=mix(cold,sun,tone)+float3(.11,.10,.085);
            tint+=hue*w*(.05+.81*beam)+hue*trail*beam*.58;
        }
        col+=tint*(.53+1.21*Q[39].z);
        float resonance=packet(sin(6.81*radius-1.08*BEAT),.23);
        col+=pearl*resonance*(.012+.076*t)*(.37+.63*closeup)*smoothstep(.25,.88,radius);
        float feed=1.-smoothstep(.026,.267,radius);
        col+=feed*sun*(.021+.33*PULSE.w+.48*Q[25].w);
        col+=pearl*(.016+.038*spokes)*smoothstep(.26,1.56,radius);
    }
    // The moving light travels along the actual boom segments. Suppress
    // spill when the camera closes on the record cover.
    float along=abs(world.z+.18*world.x)+world.y*.063;
    float bounce=wavefront(along,15.31,.32,Q[44],1.04);
    float detail=packet(world.y+.14+.076*world.z-.14*PAN,.09);
    float base=Q[55].x==31.?(.51-.38*P):1.;
    float3 flash=base*(bounce*(cold+float3(.39,.35,.21))*(.27+1.22*edgeLight)+detail*sun*.22*PULSE.x);
    flash+=edgeLight*metal*(.15*PULSE.z+.27*PULSE.w)*sun;
    return col+score*flash*(.74+.26*shadow);
}
inline float3 polarCurtain(float3 d,float3 c,float radius,float3 axis,float spin,float3 l,int id,float limb,U,M){
    if(Q[35].z<.011||limb<-.70||limb>.142||MODE==4)return float3(0.);
    if(!(id==1||id==3||id==4||id==5||id==6||id==8))return float3(0.);
    float t=Q[37].w;
    float3 result=0.;
    float3 equator=normalize(cross(axis,float3(0,0,-1.)));
    float3 front=cross(equator,axis);
    float3 view=c/radius;
    float3 tangent=d*dot(d,view)-view;
    float limit=dot(tangent,tangent);
    float3 aurora=id==1?float3(.056,1.16,.59):id==3?float3(.18,.54,1.46):id==8?float3(1.26,.45,.035):float3(.026,.84,1.13);
    float3 upper=id==8?float3(.67,.28,.106):float3(.64,.115,1.24);
    float field=Q[35].z;
    float opacity=0.;
    // Intersect a stack of emitting layers. The same polar coordinate is
    // evaluated above and below the limb; the visible foot follows the map.
    float height=id==1?.067:(id==8?.081:.117);
    for(int j=0;j<12;j++){
        float s=(float(j)+.36)/12.;
        float shell=1.004+s*height;
        float disc=shell*shell-limit;
        if(disc<0.)continue;
        float3 n=(tangent-d*sqrt(disc))/shell;
        float lat=dot(n,axis);
        float lon=atan2(dot(n,equator),dot(n,front))-tau*spin;
        float local=cos(3.*lon+.23*t+.61*sin(5.*lon-.25*t));
        float gate=.64+.36*sin(4.*lon+1.87*lat+.43*t);
        float signal=pulseBand(.5+.47*sin(2.*lon+.38*t),f);
        float footprint=.741+.052*local+.041*sin(6.*lon+.17*t)+.016*s+.011*sin(19.*lon+local-.42*t);
        float curtains=abs(abs(lat)-footprint);
        if(curtains>.168)continue;
        float u=lon+.064*s+.031*sin(.48*t+6.*lon);
        float rib=powr(.5+.5*cos(207.*u+3.11*sin(41.*u-.49*t)+.26*t),2.f);
        float noise=m[13].sample(wrap,float2(7.*u/tau-.012*T,lat*1.7+.009*T),level(1.42)).x;
        float structure=packet(curtains,.012+.021*noise+.019*s);
        float base=packet(curtains,.058)*.14;
        float luma=1.-smoothstep(-.26,.51,dot(n,l));
        float flash=powr(.5+.5*cos(7.0*lon-4.7*BEAT),6.f)*(.21+.42*PULSE.y);
        float envelope=(.22+signal+.68*PULSE.x+.56*flash);
        float vertical=exp(-3.47*s)*(.49+.51*smoothstep(0.,.16,s));
        float rays=(structure*(.21+.77*rib)*noise+base)*vertical;
        float path=min(3.36f,.81f/max(.12f,sqrt(disc)));
        float power=rays*path*gate*envelope*(.32+.73*luma);
        float3 glass=mix(aurora,upper,smoothstep(.17,.83,s));
        result+=glass*power*.227;
        opacity+=power;
    }
    return result*field/(1.+.044*opacity);
}
inline float3 stormLight(float3 col,float2 uv,float3 n,float3 l,int id,U,M){
    float time=Q[37].w;
    float br=lum(col);
    float2 v=uv*float2(6.,9.);
    float3 high=m[13].sample(wrap,v+float2(time*.011,0.),level(1.)).rgb-.5;
    float3 detail=m[13].sample(wrap,v*float2(1.,2.6)+.072*high.xy+float2(time*.008,0.),level(1.)).rgb-.5;
    float wave=uv.y*52.-uv.x*3.+.011*time+high.x*.55+.23*detail.z+br*.42;
    float polar=sin(tau*wave-.53*time);
    float3 c1=id==3?float3(1.08,.51,.16):float3(.18,.54,1.19);
    float3 c2=id==3?float3(.31,.65,1.2):float3(.26,1.25,1.06);
    float band=pulseBand(1.-uv.y,f);
    float dr=noteGlow(Q[46],.0,.096);
    float strike=exp(-abs(uv.y-.19-.63*Q[46].z)*68.)*dr;
    float balance=packet(polar,.109)*(.19+.81*band);
    float day=smoothstep(-.06,.18,dot(n,l));
    float3 light=mix(c1,c2,smoothstep(.19,.89,band));
    float3 pigment=col*(.72+.56*light)+light*(balance*.14+.46*strike)*day;
    if(id==3){
        // Spiral along the storm itself. No edge refraction on Jupiter's limb.
        float2 xy=(fract(uv-float2(.366,.611)+.5)-.5)/float2(.029,.035);
        float rad=length(xy);
        float ripple=kickWave(rad,3.2,.075,.74,f);
        float theta=(.91*AT+.34)*exp(-.81*rad*rad);
        float2 uv0=rot(xy,theta);
        float2 flowA=m[13].sample(wrap,uv0*.135+float2(.113,.343),level(.87)).rg-.5;
        float2 advected=rot(xy+.079*flowA,theta+.11*flowA.x);
        float2 flowB=m[13].sample(wrap,advected*.31+float2(.003*AT,.21),level(1.23)).gb-.5;
        float2 flowC=m[13].sample(wrap,advected*.93+flowB*.045,level(1.66)).xy-.5;
        float q=length(advected+.023*flowB+.012*flowC);
        float vorticity=sin(q*38.+1.71*flowA.x+1.26*flowB.r+.62*flowC.g+AT*.36);
        float broad=.61*flowA.r+.67*flowB.y+.33*flowC.x;
        float filament=exp(-abs(vorticity)*3.6)*smoothstep(-.13,.27,broad);
        float shell=1.-smoothstep(.63,1.28,rad);
        float t0=.047+.24*band+.39*ripple;
        float3 sulfur=float3(1.21,.394,.081);
        float3 ink=float3(.042,.011,.021);
        float rough=smoothstep(-.43,.51,broad)*.75+.25*day;
        pigment=mix(pigment,ink,shell*(.049+.27*smoothstep(-.01,.41,broad))*day);
        pigment+=(sulfur*filament*(.15+.27*band)+ripple*(.14+.43*rough)*sulfur)*day*shell;
        pigment+=float3(.096,.33,.83)*t0*rough*exp(-sq((q-1.05)*6.));
        // Moving cloud cells catch the percussion below the cloud deck.
        // Illuminate connected banks at the periphery of the storm.
        float4 hit=Q[44];
        float rise=noteGlow(hit,.042,.128);
        float phi=hit.z*tau+.49;
        float2 spot=xy-float2(cos(phi),sin(phi))*(1.18+.11*hit.z);
        float g=length(spot+.053*flowB);
        float air=exp(-g*8.1)*(.42+1.81*rough);
        float cell=packet(advected.x+flowA.y*.53,.032);
        pigment+=float3(.79,.86,1.7)*(1.32+cell)*rise*air*day;
    }
    return mix(col,pigment,Q[35].y*(MODE==4?.18:.57));
}
