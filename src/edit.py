"""One 120 BPM editorial score, conformed to the supplied music file by timing.json.
All shot times below are seconds in the nominal score. Photographic exposures
and the record's 3.6 second rotation use elapsed time, independent of the score.
"""
import json, bisect, functools
from camera import *
from trails import load,spline,jove_offset,flyby_center
from scipy.interpolate import PchipInterpolator
from attach import root
SHOTS=[
    (0,'needle'),(8,'turntable'),(12,'engraving'),(19,'hydrogen'),
    (24,'rotation'),(28,'sunrise'),(32,'departure'),(40,'lunar'),
    (48,'alignment'),(56,'giant'),(64,'swing'),(72,'vortex'),
    (76,'io'),(80,'plume'),(83,'caldera'),(87,'reverse'),(90,'ice'),(96,'saturn'),
    (104,'titan'),(112,'split'),(116,'uranus'),(122,'neptune'),
    (128,'crescent'),(136,'flip'),(144,'optics'),(150,'earth'),
    (158,'lens'),(160,'wind'),(172,'boundary'),(182,'light'),
    (190,'harp'),(192,'carrier'),(202,'dedication'),(208,'voice'),(216,'outbound')]
GREETING=212.18
def cut_index(name):return [q[1] for q in SHOTS].index(name)
# Geographic Pele coordinates on the 1 km plate carree mosaic. The same
# radius, compass basis and center drive the map, lava fissure and every particle.
PELE=V((5723+1821.46*radians(104.4))/11445.,(2862+1821.46*radians(18.68))/5723.,300./1821.46)
def place_pele(f,normal=None,roll=0.):
    phi=(.5-PELE[1])*pi
    if normal is not None:
        n=unit(normal)
        towards=unit(np.cross(n,V(0,0,-1)))
        up=unit(np.cross(towards,n))
        north=up*cos(roll)+towards*sin(roll)
        axis=unit(sin(phi)*n+cos(phi)*north)
        r=unit(np.cross(axis,[0,0,-1]));front=np.cross(r,axis)
        spin=PELE[0]-.5+math.atan2(np.dot(n,r),np.dot(n,front))/math.tau
        f[18]=*axis,spin
    axis=f[18,:3]
    r=unit(np.cross(axis,[0,0,-1]));front=np.cross(r,axis)
    longitude=(.5+f[18,3]-PELE[0])*math.tau
    loc=unit(axis*sin(phi)+(front*cos(longitude)+r*sin(longitude))*cos(phi))
    if normal is not None:assert np.linalg.norm(loc-n)<1.e-5
    east=unit(np.cross(loc,axis));north=unit(np.cross(east,loc))
    f[32]=*loc,PELE[2]
    f[33]=*east,PELE[0]
    f[34]=*north,PELE[1]

def configuration():
    p=root/'data/timing.json'
    return json.loads(p.read_text())
def conform(t,c):
    if t==0:return 0.
    return c['beat']+float(t)*120./c['bpm']
def boundaries(c):
    return [conform(t,c) for t,_ in SHOTS]+[c['duration']]
def get_shot(t,c):
    steps=boundaries(c)
    i=min(len(SHOTS)-1,max(0,bisect.bisect_right(steps,t)-1))
    return i,(t-steps[i])/(steps[i+1]-steps[i]),steps[i+1]-steps[i]
@functools.cache
def curve(key):return spline(key)
@functools.cache
def groups():return json.loads((E/'maps/paths.json').read_text())
def marker(key,time):
    x=curve(key)
    return x(min(x.x[-1],max(time,x.x[0])))
# Mission days counted from 21 August 1977. Each craft meets its boundary
# on the exact sampled date. Interpolate time without velocity discontinuities.
passage=PchipInterpolator([160.,169.5,176.,182.],[4560.,12788.,15051.,18016.])
def crossing(f,second,p):
    t=172.+p*10. if second else 160.+p*12.
    when=float(passage(t))
    path(f,'far',when,1.-ramp(.87,1.,p) if second else ramp(0,.11,p))
    # The shape is illustrative, with the two observed heliopause radii.
    f[27,0]=121.602-2.585*ramp(12788.,15051.,when)
    f[27,1]=float(second)
    f[22,:3]=marker('two',15051.) if second else marker('one',12788.)
    f[22,3]=(t-(176. if second else 169.5))*1.001
def path(f,key,when,fade):
    off,k=groups()[key]
    f[28]=k,off,when,fade
    f[31,0]=k
    if key in ('tour','far'):
        f[29,:3]=marker('one',when);f[30,:3]=marker('two',when)
        f[27,2]=.004 if key=='tour' else .00054
        if key=='tour':
            for j,n in enumerate(['earth','jupiter','saturn','uranus','neptune']):
                f[[22,23,13,21,26][j],:3]=marker(n,when)
    else:
        rad=71492 if key=='gravity' else 60268
        for j,item in enumerate(['flyby'] if key=='gravity' else ['fork1','fork2']):
            a=curve(item)
            peri=a.x[np.argmin(np.linalg.norm(a(a.x),axis=1))]
            moment=peri+(when-.5)*(a.x[-1]-a.x[0])
            f[29+j,:3]=marker(item,moment)*(149597870.7/rad)
            if key=='gravity':
                f[29+j,:3]+=jove_offset(moment)
        f[27,2]=16.
def fly(f,planet,theta,when,key,view,roll,scale,sun,spin,offset=(0.,0.)):
    point=np.zeros(3)
    target=point
    if key=='gravity':
        a=curve('flyby')
        point=jove_offset(flyby_center()+(when-.5)*(a.x[-1]-a.x[0]))
        target=point*.43+V(-1.,0.,-1.)
    lens(f,target=target,orbit=(*view,scale),fov=theta,roll=roll,offset=offset)
    path(f,key,when,ramp(0.,.06,f[1,0])*(1.-ramp(.94,1.,f[1,0])))
    position=f[3:6,:3]@(point-f[2,:3])
    f[14]=position[0]+offset[0]*position[2]*f[2,3],position[1]+offset[1]*position[2]*f[2,3],position[2],1.
    f[15]=*unit(f[3:6,:3]@V(0,1,0)),spin
    f[16]=*unit(sun),planet
    f[31,2]=1.
def aimsky(f,lon=.0,lat=0.,tilt=.0,power=.9):
    # Pick a fixed stellar sight line for this shot from its opening direction.
    v=f[5,:3]
    f[11]=-math.atan2(v[2],v[0])+lon,-math.asin(v[1])+lat,tilt,power
def lighting(f,x,y,power,s,contrast=.84):
    f[12]=x,y,power,s
    if f[6,3]:
        sun=unit(f[3,:3]*(x-f[10,0])*f[2,3]+f[4,:3]*(y-f[10,1])*f[2,3]+f[5,:3]*contrast)
        f[6,:3]=sun
        f[8,:3]=unit(np.cross([0.,1.,0.],sun));f[9,:3]=unit(np.cross(sun,f[8,:3]))
def main_frame(i,p,dur,t,w=3840,h=2160,energy=0.):
    shot=SHOTS[i][1];u=ease(p);a=p*dur;g=.62*p+.38*u
    f=start(w,h,t,0,p,dur)
    f[25,2]=energy
    def mode(id):f[0,3]=id
    def sky(*args):aimsky(f,*args)
    def cam(az,el,r,**kw):lens(f,orbit=(az,el,r),**kw)
    def disc(k,center,roll,inc,scale,offset,turn,az,focus=-.1,aperture=.4,beam=.32):
        mode(k);f[11,3]=.016;f[22]=*center,radians(roll),radians(inc);f[23]=scale,*offset,turn
        f[26]=az,focus,aperture,beam
    if shot=='needle':
        disc(1,(0,0),19-12*g,66+5*p,.019+.037*g,(.81-.124*g,.055+.19*g),a*math.tau/3.6,.595-.51*g,.46-.87*g,2.35)
        f[27]=.51-.83*g,-.15-.16*p,.68+.47*g,.276*(1.-ramp(.13,2.13,a))+.0018*energy
        f[1,2]=.53+.22*p;f[1,3]=ramp(0,.92,a)
        f[24]=.172,.03,.56,1.02
    elif shot=='turntable':
        disc(1,(0,0),-16+9*g,59-24*g,.38+.49*g,(.42*(1.-g),.087),a*math.tau/3.6-.7,-.86+.4*p,-.28,.77)
        f[1,2]=.71
    elif shot=='engraving':
        near=.5-.5*cos(pi*p)
        sc=1.12*pow(.092,near)
        disc(2,(0,0),6-7*g,19-9*g,sc,(.375*near,-.722*near),0.,-.5+.46*g,0,.33,.54-1.33*g)
        f[27,0]=ramp(.46,.9,p)
        f[1,2]=1.18
    elif shot=='hydrogen':
        mode(5);cam(-35+28*g,18-14*g,3.32-.91*g,target=(0.,0.,0.),roll=-12*p)
        sky(.0,.12,.23,.153)
        f[28]=126000,0,0,.66;f[24,0]=.245
    elif shot=='rotation':
        disc(1,(0,0),-4+6*p,12-9*p,1.21-.32*g,(.02,-.05),a*math.tau/3.6,.1-.40*g,-.1,.17)
        f[1,2]=.73
    elif shot=='sunrise':
        cam(75+p*3,-8.,16,fov=10,roll=8-13*g)
        sky(.18-.036*g,.138,.24,.25)
        body(f,1,.23-.45*g,-4.18+.51*g,3.97,tilt=15-8*p,lat=-12,spin=.238-.028*p,sun=(.11,.21+.26*p,.91))
        lighting(f,.52-.76*g,-.26+.79*g,ramp(.04,.49,p)*1.63,.040+.011*p)
        f[20,1]=.41;f[24,0]=.218
    elif shot=='departure':
        cam(-55+52*g,12+19*g,7.+12.5*g,target=(.0,.62,.33),power=1.68,roll=-26+17*g,offset=(.35+.35*g,-.21+.25*g),sun=(.66,.43,-.18))
        body(f,1,-.18-.78*g,-.67+.76*g,2.16-1.29*g,tilt=-19+12*g,lat=5,spin=.112-.063*g,sun=(.53,.53,-.47))
        sky(.22+.45*p,.28,-.36,.21)
    elif shot=='lunar':
        cam(87-14*p,27.,28.-5*p,power=1.32,roll=-14+12*g,offset=(1.24-1.74*g,-.43+.52*g),sun=(.18,.45,.86),fill=(.09,.11,.21))
        body(f,1,.86-.49*g,.40-.11*g,.42-.084*g,tilt=15,lat=-12,spin=.113-.007*p,sun=(-.6,.53,.47))
        body(f,2,-1.76-1.38*g,-.46-.54*g,1.44-.18*g,tilt=11+9*p,lat=-6,spin=.42-.043*g,sun=(-.73,.65,.57),slot=1)
        sky(-.66+.28*g,.18,.74,.50)
    elif shot=='alignment':
        mode(4)
        r=15.8*(73./15.8)**g*(1.+.145*sin(pi*g))
        cam(-119.+34*g,66.-32*g,r,target=(-1.-3*g,5.1*g,12.*g),roll=-12+13*g,fov=40.)
        path(f,'tour',18.+4389*g,ramp(0,.09,p)*(1.-ramp(.94,1.,p)))
        f[31,3]=1.
        sky(1.88+.22*g,.15,.46,.18)
        f[24,0]=.25
    elif shot=='giant':
        cam(-14-18*g,37-19*g,19.-7.2*g,target=(0,.67,.18),power=1.61,roll=-23+7*g,offset=(.96-.43*g,.35-.57*g),sun=(.28,.52,-.81))
        body(f,3,-1.12+.53*g,.12+.11*g,.90+.62*g,tilt=-19+4*p,lat=-11,spin=-.143-.074*g,sun=(.70,.48,-.31))
        f[21]=.43-.68*p,.22,-1.24,.062
        sky(2.6-.15*p,.14,-.39,.216)
    elif shot=='swing':
        mode(4);fly(f,3,37,.437+.126*g,'gravity',(-90+21*g,69.-20*g),-9+21*g,33.-9.*sin(pi*g),(.52,.21,-.53),-.08-.11*g)
        sky(-.7+.51*p,.25,.6,.36)
        f[24,0]=.207
    elif shot=='vortex':
        cam(39+3*p,-11,10,fov=10)
        body(f,3,-.45+.95*g,1.14-.14*g,4.36,tilt=-10+13*g,lat=7,spin=-.086-.093*p,sun=(.88,.09,-.42))
        f[21]=-.34+.54*g,.135,-1.58,.056
        f[1,2]=.82
    elif shot=='io':
        mode(7);cam(-16+5*p,34,3.6,fov=18)
        body(f,3,-2.26-.33*g,.37+.23*g,1.35,tilt=-11+4*p,spin=.65-.033*g,sun=(.39,.22,-.83))
        body(f,7,.397-.081*g,-.145-.013*g,.635+.169*g,tilt=-138+39*g,lat=2.+3*g,spin=.077+.016*g,sun=(-.69,.72,-.24),slot=1)
        place_pele(f)
        f[27,3]=0.
        f[28]=113000,0,0,.211
        sky(2.25,.28,-.42,.39)
    elif shot=='plume':
        mode(7);cam(14.+7.*p,-4.,8.,fov=17.,roll=-7.+6*g)
        # Local view in units of Io radii. Rebuild the pole and longitude
        # from the chosen sight line so the source stays in the same caldera.
        alpha=-.19+.25*g;beta=.155+.08*g
        normal=V(sin(alpha)*cos(beta),cos(alpha)*cos(beta),-sin(beta))
        d=2.71-.82*g
        pt=V((.265-.49*g)*d*f[2,3],(-.226-.146*g)*d*f[2,3],d)
        f[17]=*(pt-normal),1.
        f[19]=*unit(V(-.79,.48,-.02)),7.
        place_pele(f,normal,.85+.34*g)
        f[27,3]=1.
        f[28]=217000,0,0,.55
        f[24,0]=.19
        sky(2.28,.28,-.42,.31)
    elif shot=='caldera':
        mode(11)
        cam(56.+47.*g,17.+23.*g,41.-18.5*g,target=(.5,1.,-1.6),fov=38,roll=-8.+13.*g,offset=(.046-.112*g,-.13+.12*g))
        f[28]=109000,0,0,1.
        f[24]=.23,.080,.32,1.04
        f[1,2]=1.
        sky(2.02-.58*g,.21,-.68,.28)
    elif shot=='reverse':
        cam(129+41*g,3-13*p,8.25+22.8*g,power=1.68,roll=14-18*g,offset=(-.47+.15*p,.14-.5*g),fill=(.23,.144,.073))
        body(f,3,.67+.52*g,.05+.17*g,1.03-.42*g,tilt=9,lat=4,spin=.17+.04*g,sun=(-.29,.24,.89))
        body(f,7,.31+.53*g,-.32-.14*g,.066,spin=.51,sun=(-.31,.32,.74),slot=1)
        lighting(f,-.63-.24*g,.63+.24*g,.57,.019)
        sky(1.47-.41*p,.18,-.67,.41)
    elif shot=='ice':
        mode(8);cam(31-10*p,12,8.,fov=38)
        body(f,4,-.46+.44*g,-.10+.17*g,1.07,tilt=7-9*p,lat=.2+1.8*g,spin=.425+.065*g,sun=(-.72,.21,.56))
        f[27]=.133-.196*g,-.004+.026*g,.044+.116*g,0.
        f[28]=112000,0,0,1.
        sky(-1.08+.07*p,.07,.7,.45)
    elif shot=='saturn':
        cam(-53+31*g,31.+11*g,25.-8*g,roll=-26+15*g,power=1.53,offset=(.97-.36*g,-.46+.17*g),sun=(-.25,.63,-.51),fill=(.13,.14,.24))
        body(f,4,-.64+.25*g,.35-.27*g,1.38-.74*g,tilt=-9-13*g,lat=-8.-21.*g,spin=.28-.13*g,sun=(.68,.29,-.33))
        sky(2.5+.32*p,.38,-.23,.31)
    elif shot=='titan':
        cam(0,8,12,fov=25)
        body(f,4,.84-.63*g,.27-.14*g,.74,tilt=26-7*g,lat=12+5*g,spin=.365+.05*g,sun=(.79,.38,.29))
        body(f,8,-1.86-.29*g,-.48+.56*g,1.43-.61*g,tilt=21,lat=3,spin=.39+.06*p,sun=(.81,.3,.69),slot=1)
        lighting(f,-.49+.83*g,.43+.19*g,.84,.019)
        sky(1.59-.08*p,.34,.6,.25)
    elif shot=='split':
        mode(4);fly(f,4,43,.406+.188*g,'part',(108+32*g,17+11*p),14-21*g,24.+7*g,(-.68,.32,-.37),.48+.04*p)
        sky(2.11-.27*g,.11,.29,.30)
        f[24,0]=.246

    elif shot=='uranus':
        cam(21-47*g,11+14*p,31-15*g,roll=32-23*g,offset=(-1.24+.43*g,.28-.6*g),power=1.24,sun=(.37,.61,-.85),fill=(.09,.22,.28))
        body(f,5,.65+.29*g,-.13+.37*p,.65+.55*g,tilt=77+12*g,lat=-41-19*g,spin=.22+.083*g,sun=(-.61,.38,-.32))
        sky(.40-.64*p,-.25,-.61,.46)
        f[24,3]=.94
    elif shot=='neptune':
        cam(-123+71*g,22-18*g,14.-5*g,target=(0,.56,-.45),fov=24,roll=7+10*g,offset=(.59-.98*g,.24+.11*p),power=1.72,sun=(.28,.59,-.52),fill=(.071,.17,.38))
        body(f,6,.48-1.84*g,-2.21+.93*g,2.34+.54*g,tilt=-17+21*g,lat=-11,spin=.33-.18*g,sun=(.53,.82,-.20))
        f[20,1]=.73
        sky(2.8-.26*g,.34,.17,.28)
    elif shot=='crescent':
        cam(48.+7*g,17,36.+18*p,roll=-12+3*p,offset=(-.49-.64*g,.24+.24*g),power=1.06,sun=(.91,.36,-.22),fill=(.04,.11,.25))
        body(f,6,.28+.27*g,.1-.26*g,1.64-.94*g,tilt=27-8*g,lat=-15,spin=.51+.06*g,sun=(-.56,.31,.82))
        body(f,9,-.56+.49*g,-.17+.07*p,.155-.073*p,tilt=59,lat=33,spin=.066+.021*p,sun=(-.56,.31,.82),slot=1)
        sky(.58+.10*g,.16,.78,.36)
    elif shot=='flip':
        cam(53.-99*g,-12.+50*g,13.-8.45*g,power=1.62,roll=12-26*g,offset=(-.53+.49*g,-.28+.22*g),fill=(.114,.165,.28))
        lighting(f,.84-.66*g,.47-.36*g,.49+.055*energy,.014,.46)
        sky(.43-1.35*g,.06,-.41,.64)
        f[24,0]=.172
    elif shot=='optics':
        mode(10);f[22]=.28-.32*g,-.11+.19*g,.86+2.08*g,-.37+.16*g
        f[23]=g,2.18*ramp(.48,.96,p),0,0
        f[24,0]=.162
    elif shot=='earth':
        mode(3)
        f[22]=.206+.092*g,.029-.056*g,3.61-1.71*g,4.82
        f[1,2]=.76
        f[24]=.018,.0,.10,1.
        f[25,0]=.0012
    elif shot=='lens':
        mode(10);f[22]=.336-.12*g,-.09+.08*g,1.94-1.31*g,-.24+.1*g
        f[23]=1.-g,1.-ramp(.15,.35,p),0,0
        f[1,3]=1.-ramp(.46,.88,p)
    elif shot=='wind':
        mode(6)
        cam(-12.+41.74*g,28-20*g,276.+215*g,target=(-4.,5.,24.),roll=13-18*g,fov=38)
        crossing(f,False,p)
        f[28,0]+=158000
        f[31,1]=.86*ramp(.0,.22,p)
        f[1,3]=.7+.30*ramp(0,.18,a)
        sky(1.22+.44*g,.18,-.41,.225)
        f[24,0]=.23
    elif shot=='boundary':
        mode(6)
        cam(8.65-20*g,1+12*p,330.+188*g,target=(-9.,9.,47.),roll=-6+4*p,fov=34)
        crossing(f,True,p)
        f[28,0]+=135000
        f[31,1]=1.10*(1.-ramp(.78,1.,p))
        sky(.88+.37*g,-.22,.59,.38)
        f[24,0]=.19
    elif shot=='light':
        mode(9)
        cam(-133.+63*g,-8+16*g,26.-15.*g,roll=29-31*g,offset=(-1.24+1.73*g,.42-.78*g),power=1.78,sun=(.58,.27,-.91),fill=(.108,.135,.21))
        sky(.36-.58*g,.065,-.62,1.45)
        f[27,3]=.76
        f[24,0]=.19
    elif shot=='harp':
        cam(-31.+13*g,69-4*g,3.25-1.*g,target=(.0,1.85,0.),power=1.87,roll=-16.+12*g,offset=(-.22+.23*g,-.22+.24*g),sun=(.34,.25,-.91),fill=(.24,.30,.42))
        sky(.02+.14*p,.16,-.45,.76)
        f[24,0]=.218
    elif shot=='carrier':
        cam(26.-31*g,24-18*g,5.62-3.96*g,target=(.67,.13,.045),roll=-18+18*g,offset=(-.26+.32*g,-.18+.06*g),power=1.57,sun=(.67,.23,-.56),fill=(.164,.108,.064))
        sky(-.56+.38*p,-.04,.58,.44)
        f[24,0]=.13
    elif shot=='dedication':
        disc(1,(0.,0.),-6+6*g,22-9*g,.228+.29*g,(-.04+.055*g,-.385+.14*g),.35-.57*g,-1.16-.29*g,-.12,1.05)
        f[1,2]=.83
    elif shot=='voice':
        cam(39.+6*p,8.,14.,fov=25,roll=14.-3.*p)
        body(f,1,.15-.21*g,-.12+.12*g,.83-.28*g,tilt=16,lat=-10,spin=.797-.036*g,sun=(-.56,.28,-.56))
        body(f,2,1.34-.31*g,.57-.22*g,.185-.079*g,tilt=13.,lat=7,spin=.003-.003*g,sun=(-.56,.28,-.56),slot=1)
        sky(.62+.05*g,.073,.42,.52)
    elif shot=='outbound':
        mode(9)
        cam(142.+24*g,24.-15*g,12.*pow(27.,g),roll=8-15*g,offset=(-.23+.42*g,.13-.08*g),power=1.25,sun=(-.72,.44,-.11),fill=(.111,.158,.245))
        sky(-.02-.25*g,.107,-.58,1.24)
        f[27,3]=.67-.42*g
        f[1,3]=1.-ramp(.57,.97,p)
        f[24,0]=.17
    else:raise ValueError(shot)
    return f
