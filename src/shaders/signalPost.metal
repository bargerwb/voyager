// A small flare is generated at the projected feed. Pulse colours are
// reflected in camera glass. All of the picture geometry stays undistorted.
inline float3 exposureFromScene(float3 c,float3 focus,float3 glow,float2 p,U){
    float3 v=c;
    float level=Q[35].x*Q[35].w;
    if(Q[6].w>.01){
        float2 d=p-Q[55].zw;
        float envelope=PULSE.w*.46+PULSE.y*.62+.42*PULSE.x+Q[25].w*.87;
        float macro=Q[55].x==30.?1.:0.;
        float spec=.123+.81*envelope+.1*Q[39].z;
        float3 rim=prismStar(rot(d,.138*sin(.17*T)),.0026+.002*macro,.124+.22*macro);
        float3 spot=prismStar(rot(d,-.72),.0019,.059)*.38;
        float3 color=mix(float3(.23,.71,1.18),float3(1.19,.62,.23),Q[46].z);
        float shadow=smoothstep(.003,.157,lum(glow));
        v+=level*spec*(rim+.33*color*spot)*(.21+.66*shadow);
    }
    float br=lum(focus);
    float value=lum(glow);
    float3 halation=mix(float3(.14,.43,.87),float3(1.13,.55,.18),smoothstep(.15,.54,br));
    float head=abs(br-value);
    v+=level*halation*(.117*value+.072*head)*(.44+.21*PULSE.z+.36*PULSE.y);
    v*=1.-level*.025;
    return max(v,0.);
}
