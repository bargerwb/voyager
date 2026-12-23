// Optical insert, lit as a stack of coated concentric elements.
// Off-axis reflections pick up the same beam that crosses the Earth exposure.
inline float3 glass(float2 p,U,M){
    float2 pos=p-Q[22].xy;
    float3 v=float3(0.);
    float3 tint=float3(.27,.64,1.);
    float3 gold=float3(1.,.50,.156);
    float2 a=rot(pos,Q[22].w);
    float2 c=a/Q[22].z;
    float theta=atan2(c.y,c.x);
    float radius=length(c);
    float front=Q[23].x;
    float pulse=Q[23].y;
    float3 env=m[0].sample(wrap,float2(.51+c.x*.16,.5-c.y*.14),level(1.1)).rgb;
    float3 grit=m[13].sample(wrap,c*.61,level(.35)).rgb;
    float aperture=1.-smoothstep(.596,.601,radius);
    float3 lens=env*.33+tint*(.008+.073*smoothstep(.35,.59,radius))+grit*.004;
    float3 barrel=float3(.019,.029,.045)*(.11+.44*grit.x);
    for(int i=0;i<8;i++){
        float q=radius-(.61+i*.046);
        float spec=saturate(.5+.5*cos(theta*2.01+.42+sin(float(i)*1.61)*.94+P*.87));
        barrel+=mix(gold,tint,float(i)/8.)*powr(spec,2.5f)*(.021*exp(-abs(q)*98.)+.23*exp(-abs(q-.004)*652.));
        barrel*=1.-.72*exp(-abs(q+.005)*630.);
    }
    for(int i=0;i<6;i++){
        float2 offset=(i*.067-.13)*float2(.89+.28*P,.12)+float2(front*.12,-.077*P);
        float2 q=c-offset;
        float radius2=length(q);
        float r=.087+.094*i;
        float hot=saturate(.44+.56*cos(atan2(q.y,q.x)+.4*i-AT*.54));
        float3 mcol=mix(tint,gold,smoothstep(1.,6.,float(i)));
        lens+=mcol*(.029*exp(-abs(radius2-r)*20.)+.17*exp(-abs(radius2-r)*427.))*hot;
        lens+=mcol*.08*powr(hot,8.f)*exp(-sq((radius2-r)*13.));
    }
    float2 point=c-float2(-.31+.56*front,-.083+.14*front);
    float3 sparkle=float3(1.,.78,.52)*(.14*exp(-length(point)*12.)+5.*exp(-length(point)*143.));
    sparkle+=float3(.31,.53,1.)*.38*exp(-abs(point.y)*411.-abs(point.x)*3.);
    lens+=sparkle*(.78+pulse*3.4);
    lens+=sunColor*(.076+pulse*.67)*exp(-abs(point.x-.23*point.y)*22.);
    if(SIGNAL){
        // The same moving glints are caught here in a series of coatings.
        for(int i=0;i<4;i++){
            float4 hit=Q[46+i];
            float ring=.043+.41*hit.z+hit.x*.29;
            float glint=noteGlow(hit,0.,.16);
            float face=powr(.5+.5*cos(theta-hit.z*tau-.48*hit.w-.91*hit.x),5.f);
            float3 lit=mix(tint,gold,hit.z);
            lens+=lit*(packet(radius-ring,.0044)*.34+packet(radius-ring,.039)*.103)*glint*(.48+1.81*face)*Q[35].x;
        }
        barrel+=gold*packet(radius-.77,.014)*PULSE.z*.147*Q[35].x;
    }
    v=mix(barrel,lens,aperture);
    v+=float3(.10,.19,.28)*exp(-abs(radius-.994)*89.)*(.34+.66*sq(sin(theta+.86)));
    return v*(1.-smoothstep(1.,1.23,radius));
}
