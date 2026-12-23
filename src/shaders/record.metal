// Macro lens. The disc is a moving plane with real relief in its cylindrical
// grooves. Resolve the groove frequency as an anisotropic highlight at distance.
inline float3 record(float2 p,float3 color,U,M) {
    float2 st=rot(p-Q[22].xy,Q[22].z);
    float inc=Q[22].w;
    float slope=max(.005f,cos(inc)+st.y*LENS*sin(inc));
    float2 localPos=float2(st.x*cos(inc),st.y)*Q[23].x/slope+Q[23].yz;
    float2 surface=rot(localPos,Q[23].w);
    float rad=length(localPos),theta=atan2(localPos.y,localPos.x);
    float cutoff=max(.000001f,fwidth(rad));
    float edgeAlpha=smoothstep(-cutoff,cutoff,1.-rad)*smoothstep(.020,.024,rad);
    if(edgeAlpha<.0001||slope<=.0051)return color;
    float defocus=abs(st.y-Q[26].y)*Q[26].z;
    float focal=1./(1.+sq(defocus));
    float l=log2(max(.001f,cutoff*1010.))+defocus;
    float3 gold=float3(1.,.46,.092);
    float specAngle=theta-Q[26].x;
    float spec=abs(sin(specAngle+.012*sin(90.*rad)*.15));
    float3 specCol=mix(float3(1.,.57,.14),float3(.26,.51,.87),smoothstep(.09,.92,-cos(specAngle)));
    float4 scale0=m[13].sample(wrap,surface*1.2,level(max(.0f,l))).rgba-.5;
    float4 scale1=m[13].sample(wrap,surface*8.,level(max(.0f,l+1.))).rgba-.5;
    float2 grooveUV=float2(rad*4.,(theta+Q[23].w)*.024);
    float grooves=m[13].sample(wrap,grooveUV,level(max(.0f,l))).g-.5;
    float3 finish=float3(0.);
    if(MODE==1){
        float turns=rad*1280.+atan2(surface.y,surface.x)/tau;
        float phase=turns*tau+.4*scale1.r+.65*scale0.y;
        float pulse=mix(1.,1.13,Q[25].z);
        float bump=sin(phase)+.2*sin(2.*phase)+.14*sin(3.*phase);
        float contrast=focal*(1.-smoothstep(.13,.48,cutoff*1280.));
        float texture=1.+.24*grooves+.04*scale1.r;
        float anisotropic=exp(-sq((spec-.048*bump*contrast)*6.));
        float lobe=exp(-sq((spec-.013*bump*contrast)/( .025+.014*defocus)));
        float stripe=.52+.48*cos(phase);
        float3 key=specCol*(.14+.74*anisotropic+3.4*lobe*pulse*focal);
        float3 radial=gold*(.035+.08*sin(rad*38.)*.2+.065*exp(-sq((rad-.64)*5.)));
        float3 edgeTint=float3(.17,.36,.6)*exp(-sq((spec-.43)*17.))*.15;
        float3 prism=float3(.54+.46*cos(44.*spec+float3(.0,2.1,4.2)));
        finish=(key+radial+edgeTint)*texture*(1.-contrast*stripe*.70);
        finish+=prism*.051*anisotropic+gold*(.026+.21*powr(saturate(bump),13.f))*contrast;
        finish*=.69+.31*smoothstep(.17,.61,rad);
        float2 uv=float2(.4904,.4932)+float2(.480,-.480)*surface;
        float3 label=lin(m[17].sample(edge,uv,level(max(0.f,l))).rgb);
        float3 engraving=(label*float3(1.34,.88,.49)*(.72+anisotropic)+gold*.002+specCol*.048*lobe);
        if(Q[35].x>.0001){
            // Diffraction along the spiral stays on the record as it turns.
            float t=Q[37].w;
            float wave=rad*4.13+spec*.68+.28*sin(16.*rad+theta*2.+.96*t);
            float shift=wave+.117*t+.109*grooves+.029*stripe*contrast;
            float3 tint=lustre(shift);
            float band1=exp(-sq(7.*sin(30.*rad+spec*3.-t*1.25)));
            float band2=powr(.5+.5*cos(47.*rad+10.*spec+t*1.5),3.f);
            float3 rainbow=finish*(.22+tint*1.33)+(.7+.64*Q[37].z)*tint*(.041+.09*band2+.17*band1);
            rainbow+=lustre(shift+.38)*(.015+.12*bump*bump*contrast)*(.68+.38*Q[37].y);
            float strength=Q[35].x;
            float noteBand=pulseBand(saturate((rad-.48)*1.95),f);
            float pulse=kickWave(rad-.43,1.07,.018,.7,f);
            float needleWave=wavefront(rad-.482,1.05,.017,Q[44],.81);
            float shimmer=packet(spec+.34+.23*sin(1.3*t),.033)*PULSE.z;
            float3 flash=float3(1.,.76,.20)+.76*lustre(.07+.21*sin(t*.41));
            rainbow+=flash*(.34*pulse+.26*needleWave+.46*shimmer)*(.61+.57*noteBand);
            rainbow+=tint*noteBand*noteBand*(.159+.10*stripe);
            if(SIGNAL){
                float3 sheen=finish*mix(float3(1.),.52+tint*.93,.36*Q[35].y);
                float3 warm=float3(1.,.63,.14);
                float3 cool=float3(.09,.58,1.1);
                float amp=.58+.52*noteBand;
                float sparkle=packet(.76*cos(theta*2.+.61*t)+.41,.093);
                // At macro scale a single moving highlight can fill the lens.
                // Leave room for the separate pressure wave at the stylus.
                float gain=Q[55].x<.5?.53:1.;
                sheen+=gain*amp*(warm*needleWave*.62+cool*pulse*.45+flash*shimmer*.37);
                sheen+=tint*(.054+.051*stripe)*noteBand*noteBand*amp+.122*tint*band1;
                sheen+=sparkle*PULSE.w*warm*.22;
                finish=mix(finish,sheen,min(1.f,strength));
            }else finish=mix(finish,rainbow,.72*strength);
        }
        finish=mix(engraving,finish,smoothstep(.473,.481,rad));
        finish+=gold*.62*exp(-abs(rad-.483)*940.)*(.27+anisotropic);
        finish+=float3(.91,.64,.35)*exp(-abs(rad-.992)*360.)*(.31+anisotropic);
    }else{
        float2 uv=float2(.4982,.4957)+float2(.447,-.447)*surface;
        float3 cover=m[11].sample(edge,uv,level(max(.0f,l))).rgb;
        float3 smoothCover=m[11].sample(edge,uv,level(max(3.1f,l+1.))).rgb;
        float etched=saturate((lum(cover)-lum(smoothCover))*.96+.36*smoothstep(.36,.9,cover.b));
        float2 sweep=rot(localPos,Q[26].x);
        float band=exp(-sq((sweep.y-Q[26].w)*3.7));
        float window=exp(-sq((sweep.y-Q[26].w-.23)*25.));
        float3 brush=m[13].sample(wrap,rot(surface,-.66)*float2(.24,6.),level(max(.0f,l))).rgb-.5;
        float3 cast=float3(.56,.32,.095)*(.064+.68*band+.30*window);
        finish=lin(cover)*float3(1.08,.95,.86)*(.43+.75*band);
        finish+=cast*(.47+.18*brush.r+.43*brush.g+.12*scale1.g+scale0.a*.47)*(.33+cover.r);
        finish+=float3(1.,.68,.26)*etched*(.40+band*1.25);
        finish+=float3(.34,.56,.9)*.085*exp(-sq((sweep.y-.61)*7.))*(.16+brush.y+cover.r);
        finish+=gold*exp(-abs(1.-rad)*310.)*(.4+band);
        float2 atom=(uv-float2(.666,.818));
        float source=exp(-sq(length(atom)*10.3));
        finish+=float3(.92,.66,.27)*source*(.073+1.34*etched)*Q[27].x;
        if(Q[35].x>.0001){
            float groove=length(atom)*8.85-.79*AT;
            float close=kickWave(length(atom),.41,.009,1.,f);
            finish+=lustre(groove*.36)*etched*Q[35].x*(.22+1.65*powr(.5+.5*cos(tau*groove),6.f));
            finish+=float3(.72,.87,1.2)*Q[35].x*(.95*close+1.26*PULSE.y*source)*((SIGNAL?.024:.08)+etched);
        }
    }
    return mix(color,finish,edgeAlpha);
}
// A virtual darkroom. Three filtered exposures resolve into the actual NAC
// product. Earth stays on its measured source coordinate throughout the reveal.
inline float3 photograph(float2 p,U,M){
    float2 u=(p-Q[22].xy)*float2(.5,-.505)/Q[22].z+float2(.59459459,.51896813);
    float3 original=m[12].sample(edge,u,level(max(0.f,log2(5230./(SZ.y*Q[22].z))))).rgb;
    float y=lum(original);
    float3 density=original*original;
    float3 progress=smoothstep(float3(-.03,.26,.56),float3(.38,.70,.98),float3(P*Q[22].w-u.y*.11));
    float3 tone=mix(float3(y*y*.22),density,progress)*(.15+.85*progress);
    float mask=smoothstep(.0,.008,min(min(u.x,1.-u.x),min(u.y,1.-u.y)));
    return tone*mask;
}
