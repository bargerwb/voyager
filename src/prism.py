"""Cues for a second optical treatment. Same cuts, cameras, shutter and audio.
Controls are stored per exposure. All timing refers to the original recording."""
from edit import *
# material, strength, film, refraction, emission, hue (cycles), echoes
CUES={
    'needle':    (1,.97,1.23,.61,.68, .01,.17),
    'turntable': (1,.92,1.28,.84,.76, .09,.68),
    'engraving': (1,.75,.84,.35,.27, .93,.23),
    'hydrogen':  (3,1.,1.03,.96,1.37,.60,.67),
    'rotation':  (1,1.,1.37,.92,1.15,.05,.82),
    'sunrise':   (2,.94,.83,.62,.90,.04,.71),
    'departure': (2,.97,.95,.74,.89,.62,.48),
    'lunar':     (2,.97,1.11,.67,1.28,.48,.44),
    'alignment': (3,.86,.78,.52,.94,.65,.13),
    'giant':     (4,1.,1.04,1.14,1.05,.07,.57),
    'swing':     (3,.84,.91,.58,1.12,.10,.17),
    'vortex':    (4,1.,1.43,1.92,1.12,.04,.36),
    'io':        (2,.90,.90,.43,.86,.72,.24),
    'plume':     (2,.79,.80,.38,.58,.62,.16),
    'caldera':   (4,1.,1.43,1.18,.72,.04,.42),
    'reverse':   (2,1.,1.32,.95,1.37,.20,.76),
    'ice':       (5,1.,1.28,1.38,1.16,.55,.82),
    'saturn':    (5,1.,1.36,.94,1.21,.86,.83),
    'titan':     (2,.97,1.18,.81,1.24,.07,.41),
    'split':     (3,.92,.81,.49,1.12,.72,.28),
    'uranus':    (2,.97,1.16,1.,1.05,.58,.56),
    'neptune':   (4,1.,1.21,1.14,1.21,.55,.63),
    'crescent':  (2,.93,1.03,.74,.95,.63,.45),
    'flip':      (5,1.,1.42,1.16,1.32,.57,.92),
    'optics':    (5,1.,1.21,1.2,1.25,.48,.79),
    'earth':     (0,0.,0.,0.,0.,0.,0.),
    'lens':      (5,.49,.85,.32,.52,.68,.28),
    'wind':      (6,1.,1.28,1.14,1.24,.57,.69),
    'boundary':  (6,1.,1.35,1.27,1.38,.87,.75),
    'light':     (6,1.,1.25,1.10,1.05,.55,.75),
    'harp':      (5,1.,1.49,1.14,.95,.06,.98),
    'carrier':   (5,.95,1.28,.73,.94,.86,.46),
    'dedication':(1,.89,1.11,.49,.62,.02,.37),
    'voice':     (2,.77,.68,.38,.78,.57,.19),
    'outbound':  (6,.94,.88,.82,.99,.73,.64),
}
# Maximum area reached by the mirror, folds, start rotation, angular speed,
# optical magnification and an aperture envelope. Four values = in/out in score seconds.
MIRRORS={
    'turntable':(.68,5,-.43,.115,1.28,(1.,3.,3.40,4.42)),
    'hydrogen':(.88,6,-.04,-.117,1.04,(1.,3.45,4.2,5.53)),
    'rotation':(1.06,8,.45,.139,1.35,(1.,3.30,4.53,5.)),
    'vortex':(.51,5,.11,.08,1.2,(1.,2.65,3.,4.16)),
    'reverse':(.51,4,.28,.068,.88,(.25,2.51,4.,5.)),
    'ice':(1.28,6,.02,-.097,1.4,(2.,5.61,6.5,7.)),
    'saturn':(.67,4,-.45,.105,1.26,(2.63,5.48,5.88,8.)),
    'uranus':(.48,5,.55,-.088,1.18,(1.,4.25,4.67,6.17)),
    'neptune':(.54,7,-.34,.128,1.47,(2.12,4.7,5.04,6.55)),
    'flip':(1.22,7,-.13,.186,1.22,(1.0,4.9,6.2,8.1)),
    'optics':(1.2,9,.17,-.135,1.07,(-1.4,.6,2.4,5.5)),
    'wind':(.46,8,.0,.078,1.,(-1.4,1.,2.6,7.)),
    'boundary':(.56,9,.0,-.142,1.28,(3.1,6.1,7.7,10.4)),
    'light':(.65,6,.2,-.058,1.11,(5.24,7.79,8.4,9.)),
    'harp':(1.23,8,-.2,.291,1.54,(-.12,1.43,2.21,3.)),
    'carrier':(.55,6,.41,.11,1.14,(-2.,.18,.85,3.26)),
    'outbound':(.82,5,.33,-.095,1.53,(.63,4.3,5.28,8.6)),
}
@functools.cache
def music():
    return np.load(root/'data/modulation.npy')
def direct(x,c):
    """Leave the classic camera, body transforms and envelope intact."""
    assert set(CUES)==set(k for _,k in SHOTS)
    sig=music()
    sec=x[:,0,2].astype('f8')
    bass,air,body,wide,phase,pluck,pitch=(np.interp(sec,sig[:,0],col) for col in sig[:,1:].T)
    for i,f in enumerate(x):
        name=SHOTS[get_shot(round(sec[i],5)+.000015,c)[0]][1]
        style,amp,film,bend,aur,hue,ghost=CUES[name]
        p=float(f[1,0]);a=p*float(f[1,1])/1.001
        fx=0.;fy=0.
        # Slightly follow the compositional center for refraction and light.
        if name in ('wind','boundary','alignment'):
            q=f[3:6,:3]@(-f[2,:3])
            fx,fy=q[:2]/q[2]/f[2,3]
        if name=='swing':
            fx,fy=f[14,:2]/f[14,2]/f[2,3]
        if name in ('giant','io','voice','lunar','crescent','uranus','saturn','split','titan'):
            fx,fy=f[14,:2]/f[14,2]/f[2,3]*.72
        if name in ('departure','light','flip','carrier','harp','outbound'):
            fx,fy=f[10,:2]*.59
        if name=='vortex':
            fx,fy=-.37+.67*p,.17-.29*p
        if name=='plume':
            loc=f[17,:3]+f[32,:3]*f[17,3]
            fx,fy=loc[:2]/loc[2]/f[2,3]
        if name=='caldera':
            q=f[3:6,:3]@(-f[2,:3]);fx,fy=q[:2]/q[2]/f[2,3]+f[10,:2]
        if name=='sunrise':fx,fy=f[12,:2]
        if name=='needle':amp*=.38+.62*ramp(.0,3.75,a)
        if name=='engraving':amp*=1.-.37*ramp(.40,.93,p)
        if name=='optics':amp*=1.-ramp(.55,.995,p)
        if name=='voice':amp*=1.-.61*ramp(.21,.63,p)
        if name=='outbound':amp*=1.-.93*ramp(.45,.92,p)
        strength,blades,angle,zoom=0.,6,.0,1.
        if name in MIRRORS:
            k,blades,initial,speed,magnify,shape=MIRRORS[name]
            strength=k*ramp(*shape[:2],a)*(1.-ramp(*shape[2:],a))
            angle=initial+speed*a+.094*math.sin(phase[i]*.43)+.022*pitch[i]
            zoom=magnify+.075*math.sin(phase[i]*.73)+.029*body[i]
            center=1.-ramp(.1,.88,strength)
            fx*=center;fy*=center
        f[35]=amp,film,bend,aur*(.76+.36*wide[i])
        f[36]=strength,blades,angle,zoom
        f[37]=bass[i],air[i],body[i],phase[i]
        f[38]=fx,fy,hue,wide[i]
        f[39]=style,ghost,pluck[i],pitch[i]
    assert np.isfinite(x).all()
    from performance import apply
    return apply(x,c)
