"""Signal edition. Choreograph the light sources in the scene rather than
reflecting portions of the image. Optical center, object emission, shadows,
perspective, filter exposure, ephemeris time and plate framing stay fixed."""
from prism import direct as derive_controls
from edit import *

# In order: local highlights, metal iridescence, atmospheric activity,
# light scattered by the optics. Empty space stays dark.
DESIGN={
    'needle':(1.03,.68,.0,.71),
    'turntable':(.95,.74,0.,.53),
    'engraving':(.75,.43,0.,.23),
    'hydrogen':(1.05,.88,.0,.57),
    'rotation':(1.12,.89,0.,.78),
    'sunrise':(.85,.52,1.20,.82),
    'departure':(.94,.78,1.22,.80),
    'lunar':(.98,.84,1.07,.97),
    'alignment':(.97,.62,.0,.52),
    'giant':(1.13,.84,1.21,.87),
    'swing':(1.09,.48,.64,.60),
    'vortex':(.96,.84,1.26,.51),
    'io':(.71,.43,.28,.42),
    'plume':(.68,.43,.0,.35),
    'caldera':(1.08,.57,.0,.45),
    'reverse':(1.01,.77,.6,.84),
    'ice':(1.12,.72,.35,.91),
    'saturn':(1.08,.92,.73,.77),
    'titan':(.95,.56,1.23,.64),
    'split':(.97,.66,.46,.52),
    'uranus':(.96,.89,1.23,.86),
    'neptune':(1.10,.96,1.27,.95),
    'crescent':(.64,.47,.75,.57),
    'flip':(1.08,.92,.0,1.03),
    'optics':(.92,.66,.0,.85),
    'earth':(.0,.0,.0,.0),
    'lens':(.71,.54,.0,.56),
    'wind':(1.11,.69,1.15,.69),
    'boundary':(1.07,.72,1.18,.80),
    'light':(1.15,.91,.0,1.02),
    'harp':(1.12,.90,.0,.95),
    'carrier':(.95,.70,.0,.66),
    'dedication':(.86,.57,.0,.53),
    'voice':(.54,.38,.57,.47),
    'outbound':(.77,.72,.0,.65),
}
# In-world wavefronts are only present during the two harp phrases,
# the call to the spacecraft, and the end of the greeting.
def direct(x,c):
    derive_controls(x,c)
    assert set(DESIGN)==set(k for _,k in SHOTS)
    for f in x:
        idx=int(f[55,0])
        name=SHOTS[idx][1]
        p,a=float(f[1,0]),float(f[1,1]*f[1,0])
        vals=DESIGN[name]
        f[35]=vals
        if name in ('alignment','swing','split'):f[11,3]*=1.36
        if name in ('light','outbound'):f[24,0]*=1.16
        if name=='needle':f[35]*=.30+.70*ramp(.17,1.9,a)
        if name=='engraving':f[35]*=1.-.37*ramp(.64,.98,p)
        if name=='voice':f[35]*=1.-.89*ramp(.08,.57,p)
        if name=='outbound':f[35]*=1.-ramp(.28,.82,p)
        if name=='optics':f[35]*=1.-ramp(.63,.995,p)
        if name=='crescent':f[35,2]*=.57+.56*ramp(.0,.89,p)
        radio=0.;flow=0.
        if name=='flip':radio=.95*ramp(.0,.15,p)*(1.-ramp(.62,.98,p))
        if name=='light':radio=1.24*ramp(.024,.43,p)
        if name=='harp':radio=.85
        if name=='outbound':radio=.68*(1.-ramp(.11,.62,p))
        if name in ('wind','boundary'):flow=.98*f[31,1]
        if name=='hydrogen':flow=.81*ramp(.03,.35,p)*(1.-ramp(.69,.98,p))
        f[36]=radio,flow,0.,0.
        f[55,1]=2.
    assert np.isfinite(x).all()
    return x
