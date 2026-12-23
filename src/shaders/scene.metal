fragment float4 scene(float4 pos[[position]],U[[buffer(0)]],Maps m[[texture(0)]]){
    float2 p=screen(pos.xy,f);
    float3 d=ray(p,f);
    float3 bg=heavens(d,f,m)+flare(p,f);
    if(MODE==10)bg=glass(p,f,m);
    if(MODE==5)bg=transition(bg,p,f);
    if(MODE==6)bg=wind(bg,p,f,m);
    if(MODE==9)bg=veil(bg,p,f,m);
    if(MODE==1||MODE==2)bg=record(p,bg,f,m);
    if(MODE==1&&Q[27].z>0.)bg=needle(p,bg,f,m);
    if(MODE==3)bg=photograph(p,f,m);
    bg=planet(bg,d,Q[14],Q[15],Q[16],Q[21],f,m);
    bg=planet(bg,d,Q[17],Q[18],Q[19],float4(0.),f,m);
    if(MODE==4&&Q[31].w>0.) {
        // Exaggerate diameters for a legible orrery, keeping the actual JPL centers.
        for(int i=0;i<5;i++) {
            float3 s=Q[i==2?13:i==3?21:22+i].xyz;
            float3 pos=eyeCoords(s-Q[2].xyz,f);
            if(pos.z<.01)continue;
            float2 center=pos.xy/pos.z/LENS;
            float radius=(i==0?.019:i==1?.061:i==2?.052:.037)*clamp(powr(31./pos.z,.39),.72f,1.5f);
            float radial=length(p-center)/radius;
            if(radial>5.)continue;
            int id=i==0?1:i+2;
            float3 l=normalize(eyeCoords(-s,f)+float3(.14,.17,-.65));
            float aa=i==2?.32:i==3?1.19:.12;
            float4 axis=float4(normalize(float3(sin(aa),cos(aa),i==2?-.57:.11)),.14-.15*AT);
            float4 info=float4(pos,pos.z*radius*LENS);
            float3 tint=atmTint(id);
            float3 orb=bg+tint*(.15*exp(-radial)+.04*exp(-sq(radial*.58)));
            orb=planet(orb,d,info,axis,float4(l,float(id)),float4(0),f,m);
            bg=mix(bg,orb,Q[28].w);
        }
    }
    return float4(bg,1.);
}
