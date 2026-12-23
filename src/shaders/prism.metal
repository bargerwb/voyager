// Optical print for the music edition. Work in HDR before rolloff. The input
// and all reflections are from the same moving, shutter-integrated 3D scene.
typedef array<texture2d<half>,7> Plates;
constexpr sampler silver(coord::normalized,address::mirrored_repeat,filter::linear);
inline float2 texPoint(float2 p,float aspect){return float2(.5)+p*float2(.5/aspect,-.5);}
inline float3 printSample(texture2d<half> source,float2 p,float aspect){
    return float3(source.sample(silver,texPoint(p,aspect)).rgb);
}
inline float3 prismSample(texture2d<half> src,float2 p,float2 spread,float asp){
    float3 middle=printSample(src,p,asp);
    float3 red=printSample(src,p+spread,asp);
    float3 blue=printSample(src,p-spread,asp);
    // Retain a sharp achromatic core while the outer rays separate.
    return .33*middle+.67*float3(.77*red.r+.23*red.g,middle.g,.78*blue.b+.22*blue.g);
}
inline float rhomb(float x){float d=abs(fract(x+.5)-.5);return d;}
inline float traceLine(float d,float w){return w*w/(w*w+d*d);}
inline float filament(float z){
    float d=rhomb(z);
    return .53*traceLine(d,.018)+.30*traceLine(d,.063)+.17*traceLine(d,.166);
}
inline float2 current(float2 w,float t){
    float2 a=sin(w.yx*float2(1.56,-1.12)+float2(.270,-.21)*t);
    float2 b=sin(rot(w,1.14)*2.84+a*1.13+float2(.26,.42)*t);
    float2 c=cos(w.yx*float2(-3.23,5.07)+2.13*b+a+float2(.36,-.29)*t);
    float2 d=sin(rot(w,-.65)*7.64+2.23*c+3.43*a-.43*t);
    return a*.54+b*.26+c*.146+d*.057;
}
// Stacked rays on a pleated sheet. Long, continuously moving ridges keep
// their own highlight, thin thread, shadowed fold and dispersed afterimage.
inline float3 curtain(float2 p,float2 q,float t,float hue,float drive,float tilt){
    float2 u=rot(p,tilt);
    float x=u.x+.09*q.x;
    float arch=.44*sin(x*1.59+.24*t)+.20*sin(x*2.97-.17*t)+.27*sin(.31*t);
    float folds=sin(x*3.1+1.46*q.y-.29*t);
    float s=u.y+.31*q.y+.13*q.x-arch;
    float d=.67*folds+.41*sin(3.87*x+.19*t+q.y);
    float z=s-.21*d;
    float gate=exp(-sq(z*1.89))*(.55+.45*sin(2.2*x+.89*q.y+.47*t));
    float ribbon=filament(z*3.9+.068*sin(4.61*x+t))*.77;
    ribbon+=filament(z*14.4+.57*d+.23*q.x+.06*t)*.21;
    float ridge=.13*traceLine(z-.042,.086)+.36*traceLine(z,.018);
    float3 tint=lustre(hue+.163*d+.138*s+.052*x);
    float3 foil=lustre(hue+.37+.18*s+.09*q.x);
    return gate*((.015+.172*ribbon)*tint+ridge*(.21*foil+.49*tint))*(.66+.66*drive);
}
// Concentric radio wave fronts with a second system flowing across them.
inline float3 corona(float2 v,float a,float r,float t,float hue,float level,float count,float falloff) {
    float w=log2(.189+r);
    float z=cos(a*count+sin(.31*t+w*3.6)*1.25);
    float q=sin(a*2.*count-.32*t+w*3.47);
    float m=cos(3.*a+q*.53+.21*t);
    float k=.42*z+.18*q+.22*m;
    float petals=3.14*w+.63*k-.61*t;
    float seams=filament(petals);
    float strand=filament(5.*petals+.96*z+.47*q+.27*t);
    float flare=traceLine(abs(z-.74),.098);
    float3 rim=lustre(hue+.133*z+.126*q+.21*w);
    float3 second=lustre(hue+.30+.19*w+.067*m);
    float alpha=smoothstep(.04,.58,r)*(.64+.36*sin(5.*w-t*.92+2.1*k));
    float3 fabric=rim*(.011+.097*seams+.057*strand+.17*flare*seams);
    fabric+=second*(.112*filament(a*count/pi+.75*q+w*.61+.093*t)+.036*flare)*(.14+.86*seams);
    return fabric*alpha*falloff*(.74+.56*level);
}
// Inverting a rotating triangular lattice makes a continuous multiple-scale
// diffraction pattern. Softly suppress detail below the pixel pitch.
inline float3 crystal(float2 loc,float t,float hue,float scale,float pixel){
    float2 z=loc;
    float3 out=0.;
    float jac=scale;
    for(int i=0;i<4;i++){
        float f=float(i);
        z=rot(z,.37+.066*sin(.275*t+.59*f));
        z=abs(z)-float2(.54+.136*cos(.32*t+f*1.14),.37+.13*sin(.16*t-f));
        float inv=1.43/(.42+dot(z,z));
        z=z*inv+.145*float2(sin(.44*t+f),cos(.376*t-f));
        jac=jac*inv;
        float stretch=pixel*jac;
        float rad=length(z);
        float d=rad-(.68+.136*cos(.339*t+f));
        float band=.008+stretch;
        float value=.52*traceLine(d,band)+.16*traceLine(d-.053,band*.87)+.20*traceLine(d,.055);
        float wave=sin(5.2*z.x+1.71*z.y+.7*t);
        float shine=.52+.48*wave;
        float3 l=lustre(hue+.11*f+.15*rad+.18*shine);
        out+=l*value*(.33+.67*shine)*(.22-.038*f)*(1.-smoothstep(.018,.082,stretch));
    }
    return out;
}
inline float2 facet(float2 z,float a,float r,float petals,float rotation,float zoom,float t,int style){
    // Find the reflected wedge, then move through the source as it turns.
    float arc=tau/petals;
    float u=a+rotation+.095*sin(3.17*r-.46*t);
    float wedge=abs(fract(u/arc+.5)-.5)*arc;
    float skew=style==5?.17:.075;
    float radial=(r+.046*sin(6.*r-.52*t)*smoothstep(.0,.6,r))/zoom;
    float2 w=float2(cos(wedge),sin(wedge))*radial;
    w=rot(w,skew*sin(.39*t)-arc*.16+.35*sin(.24*t));
    w.x-=.041+.34*sin(.227*t);
    w.y+=.23*cos(.31*t)+.086*cos(.51*t);
    return w;
}

// Bright points are attached either to a real object or to the reflected
// geometry. A note can keep ringing independently of the next note.
inline float3 haloNotes(float angle,float distance,float blades,float t,float hue,U){
    float3 sum=0.;
    for(int i=0;i<5;i++){
        float4 note=Q[46+i];
        float dt=note.x;
        float attack=noteGlow(note,.008,.182);
        float heading=angle+.63*note.z+note.w*.187+.34*dt;
        float fan=cos(heading*blades);
        float place=.29+.78*note.z+dt*(.42+.49*note.z);
        float spot=exp(-9.*(1.-fan))*packet(distance-place,.043);
        float tail=exp(-2.4*(1.-fan))*packet(distance-place+.08,.11);
        float line=filament(5.*(distance-place)+.39*(1.-fan))*smoothstep(.27,1.,fan)*packet(distance-place,.29);
        float3 dye=lustre(.061+note.z*.66+hue+.014*t);
        sum+=attack*((dye+.34)*spot*.994+dye*(.36*tail+.22*line));
    }
    return sum;
}
inline float3 feedLight(float2 p,U){
    float2 d=p-Q[55].zw;
    if(dot(d,d)>.94)return float3(0.);
    float pulse=PULSE.w*.48+.91*PULSE.y+1.33*Q[25].w;
    float3 c=prismStar(rot(d,.19*sin(.36*Q[37].w)),.0037,.17);
    return c*(.13+pulse*1.33)*smoothstep(.0,.55,Q[6].w);
}
inline float3 opticalPrint(float3 sharp,float3 core,float3 glow,float2 p,U,thread const Plates& plate){
    float amount=Q[35].x,film=Q[35].y,bend=Q[35].z,emission=Q[35].w;
    float depth=Q[36].x,blades=Q[36].y,angle=Q[36].z,zoom=Q[36].w;
    float kick=Q[37].x,top=Q[37].y,mid=Q[37].z,t=Q[37].w;
    float2 focus=Q[38].xy;
    float hue=Q[38].z+.117*sin(.294*t)+.046*Q[39].w;
    int style=int(Q[39].x);
    float echo=Q[39].y,notes=Q[39].z,pitch=Q[39].w;
    float pixel=2./SZ.y;
    float2 v=p-focus;
    float r=max(.0001f,length(v));
    float2 n=v/r;
    float a=atan2(v.y,v.x);
    float2 q=current(v+.11*float2(sin(.273*t),cos(.31*t)),t);
    float sweep=.5+.5*cos(5.8*r-.98*t+.66*q.y);
    float edge=smoothstep(.18,1.92,r);
    float2 axis=float2(-n.y,n.x);
    float2 delta=(.005+.034*edge)*q;
    float shimmer=.81+.12*mid+.14*top;
    delta+=.0068*sin(8.1*r-2.1*t+1.7*q.y)*v;
    delta+=axis*(.002+.013*edge)*sin(.44*t-2.2*r);
    if(style==4){
        float2 swirl=current(v*1.26+q*.41,t*.71);
        delta+=(.028+.019*sweep)*swirl;
        if(MODE==11)delta*=.58;
        if(MODE==0&&Q[16].w==3.&&Q[6].w==0.){
            delta+=rot(v,.43*sin(.51*t)*exp(-sq(r*.91)))-v;
        }
    } else if(style==6){
        delta+=v*.029*sin(9.*log(.36+r)-1.8*t+.26*q.x);
    } else if(style==1||style==3)delta*=.54;
    float spectral=pulseBand(.5+.45*sin(2.*a+.43*r+.31*t),f);
    float bandTravel=r+.072*q.y+.041*cos(5.*a-.32*t);
    float pressure=kickWave(bandTravel,2.61,.111,.839,f);
    float beatRing=wavefront(bandTravel,1.84,.042,Q[44],1.07);
    float groove=(style==2?.38:(style==3?.11:style==4?.56:style==6?.88:.68));
    float breath=groove*(.018*pressure+.013*beatRing)*smoothstep(.046,.55,r);
    delta+=n*breath;
    float2 warped=p+bend*delta*amount;
    float2 spread=bend*shimmer*(.00092+.0037*edge+.0012*sweep+.00064*top)*(.77*n+.23*q);
    float3 image=prismSample(plate[0],warped,spread,ASP);
    float3 broad=printSample(plate[4],warped,ASP);
    float edgeValue=lum(abs(image-broad));
    float density=lum(broad);
    float3 ink=lustre(hue+.056*sin(1.3*t)+.19*q.x+.118*r);
    float3 accent=lustre(hue+.35+.205*q.y-.116*r+.05*t);
    float signal=.44+.23*mid+.21*kick+.21*notes;
    float gain=.16+.84*smoothstep(.014,.12,edgeValue);
    float3 ghost=0.;
    float3 mask=0.;
    // Displaced channel echoes grow from a real highlight. Keep the optical
    // axis sharp for the dish, the stylus and the two converging trajectories.
    if(echo>.001){
        float scale=.022+.035*sweep+.022*kick;
        float2 distant=focus+rot(v,scale*.33)*(1.-scale);
        float2 closer=focus+rot(v,-scale*.48)*(1.+scale*1.34);
        float3 s1=printSample(plate[1],distant+delta*.35,ASP);
        float3 s2=printSample(plate[1],closer-delta*.53,ASP);
        float3 separation=abs(s1-s2);
        ghost=echo*((ink*lum(s1)+accent*lum(s2))*.18+separation*.24)*(.45+.71*edge);
        ghost+=echo*.43*(ink*abs(lum(s1)-density)+accent*abs(lum(s2)-density))*(.37+.58*sweep);
    }
    float colorSurf=log2(.044+lum(image))*.173+.11*q.y+.062*t;
    float3 solar=lustre(colorSurf+hue);
    float3 paint=image*(.78+.33*ink)+(.27*solar+.11*ink)*lum(image);
    paint+=accent*(edgeValue*.32+.18*lum(glow))*(.47+.64*top);
    float3 frame=mix(image,paint,min(.92f,.58f*film));
    if(Q[6].w>.01)frame+=feedLight(warped,f);
    frame+=ghost;
    frame+=glow*.078*accent;
    // The universe outside the window is a different optical system on
    // each leg of the trip. Radiance fades smoothly beneath the bright forms.
    float dark=1.-smoothstep(.008,.33,density);
    float clarity=.23+.77*dark;
    float press=.65+.35*sin(.31*t);
    if(style==1){
        float wave=7.8*r+.37*q.y-.71*t+.32*sin(a*3.+.3*t);
        mask=ink*filament(wave)*(.021+.076*edge);
        mask+=corona(v,a,r,t,hue,top,8.,.58)*(.52+.48*dark);
        mask+=.34*curtain(p,q,t,hue,top,.21);
    }else if(style==2||style==4){
        float tilt=(style==2?-.51:.28)+.24*sin(t*.165);
        mask=curtain(p,q,t,hue,mid,tilt);
        mask+=.86*curtain(-p+.19,-q,t*.85,hue+.36,top,-tilt+.63);
        float gate=(.06+.78*edge)*(.72+.21*cos(3.*a+.26*t));
        mask+=crystal(v+.21*q,t,hue,1.,pixel)*gate*(style==2?.48:.84);
        if(style==4){
            float streak=filament(3.34*q.x+1.39*q.y+.24*t+2.5*density);
            float3 flame=lustre(hue+.38*q.y+.14*density+.07*t);
            frame+=flame*(.057+.155*streak)*(.26+.61*sweep)*smoothstep(.021,.24,density);
            frame+=ink*edgeValue*streak*.41;
        }
    }else if(style==3){
        float j=MODE==5?1.:.43;
        mask=corona(v,a,r,t,hue,top,6.,j);
        mask+=crystal(.91*v,t,hue+.43,1.,pixel)*j*.39*smoothstep(.24,1.79,r);
        mask+=curtain(p,q,t,hue+.23,top,.108)*.24;
    }else if(style==5){
        mask=crystal(p*.96+.14*q,t,hue,1.,pixel)*(.21+.34*edge);
        mask+=corona(v,a,r,t,hue,notes,blades,.51);
        mask+=curtain(-p,q,t,hue+.14,top,.61)*.34;
    }else if(style==6){
        float u=log(.42+r);
        float2 seed=rot(v,.23*t+.42*u)*(.89+.09*cos(t*.32));
        mask=corona(v,a,r,t*1.04,hue,mid,7.,1.34);
        mask+=crystal(seed+.08*q,t*.81,hue+.25,1.,pixel)*(.33+.69*edge);
        float3 veil=curtain(p,q,t,hue,mid,.22+.32*sin(t*.16));
        mask+=veil*(.31+.52*edge);
        mask*=.31+.73*smoothstep(.18,1.23,r);
    }
    float response=(.61+.74*spectral+.43*PULSE.x+.34*PULSE.y);
    float falloff=style==3&&MODE==4?.61+.36*smoothstep(.31,1.42,r):1.;
    frame+=emission*mask*clarity*(.71+.43*signal)*response*falloff;
    float smile=powr(.5+.5*sin(a*3.+t*.74),3.f);
    float3 currentLight=ink*.73+accent*.38;
    float3 strike=.096*pressure*currentLight+.078*beatRing*accent;
    strike*=(.27+.73*smile)*(.33+.87*spectral);
    frame+=groove*strike*(.43+.61*dark)*emission;
    frame+=mask*ink*(pressure*.66+beatRing*1.13)*groove;
    if(style==6||MODE==10){
        frame+=haloNotes(a+.147*t,r,7.,t,hue,f)*(.201+.21*notes)*edge;
    }
    // The mirror iris grows from the outside. All copies are sampled from
    // this exposure, so booms, stars, ice and shadows keep their motion.
    if(depth>.0001){
        float stop=(1.-depth)*2.54-.16;
        float open=smoothstep(stop-.315,stop+.338,r);
        float2 lens=facet(v,a,r,blades,angle,zoom,t,style);
        float macro=Q[55].x==30.?1.:0.;
        lens+=float2(-.31,.027)*macro;
        float dispersion=.0016+.0036*r+.0012*kick;
        float2 split=normalize(lens+float2(.000013,.000029))*dispersion;
        float3 reflectance=prismSample(plate[0],lens,split,ASP);
        if(Q[6].w>.01)reflectance+=feedLight(lens,f)*(.47-.37*macro);
        float3 halo=printSample(plate[4],lens,ASP);
        if(Q[55].x==23.)reflectance/=(1.+.91*lum(reflectance));
        float vr=length(lens);
        float m=cos(blades*(a+angle+.111*sin(r*3.17-.46*t)));
        float3 foil=lustre(hue+vr*.38+m*.093+.137*sin(4.3*r-t*.67));
        float3 inner=lustre(hue+.34+.21*r-.29*m+.086*t);
        float3 k=reflectance*(.32+.58*foil)+(.074+.147*inner)*lum(reflectance);
        k+=.22*halo+.61*abs(lum(halo)-lum(reflectance))*inner;
        float2 mirror=rot(lens*(-.81),.27*sin(1.3*r-t*.3))+.12*q;
        float3 trace=printSample(plate[1],mirror,ASP);
        k+=.28*inner*lum(trace)+.062*trace;
        float3 coronaLight=corona(v,a+angle,r,t,hue,mid+notes,blades,1.);
        float3 lattice=crystal(lens*1.31,t,hue+.09,1.31,pixel);
        float lit=1.-smoothstep(.053,.66,lum(k));
        k+=(coronaLight*(.58+.33*press)+lattice*.96)*emission*(.28+.81*lit);
        k+=foil*filament(vr*5.6-.57*t+.41*m+.36*pitch)*(.055+.031*kick+.053*notes);
        float rim=traceLine(r-stop,.034);
        k+=inner*rim*.048;
        float3 bloom=haloNotes(a+angle,r,blades,t,hue,f);
        k+=bloom*(.39+.172*mid+.46*notes+.34*macro);
        k+=emission*(.31*foil*pressure+.22*inner*beatRing)*(.28+.66*lit);
        k+=coronaLight*(.21+.49*PULSE.x+.29*PULSE.y);
        float focusRing=packet(lens.y-.13*sin(6.7*lens.x+.74*t),.016);
        k+=focusRing*(.074+.13*PULSE.w)*inner;
        frame=mix(frame,k,open);
    }
    frame+=gain*core*(.031-.026*saturate(depth));
    // Keep saturated hues and actual blacks when additive reflections stack.
    float exposure=style==3?.81:style==5?.65:style==6?.76:.73;
    if(Q[55].x==30.)exposure=mix(.802,.488,smoothstep(.11,.55,P));
    if(MODE==7||MODE==11)exposure=.89;
    frame*=exposure+.101*dark;
    float neutral=min(min(frame.r,frame.g),frame.b);
    frame-=neutral*(.076+film*.068)*smoothstep(.025,.53,lum(frame));
    frame*=mix(float3(.76,.78,.94),float3(1.07,1.,1.01),smoothstep(.012,.47,lum(frame)));
    frame=max(.0f,frame);
    float3 rich=mix(float3(lum(frame)),frame,1.23);
    return mix(sharp,max(float3(0),rich),amount);
}
