"""Per-exposure camera and lighting buffer for Metal."""
import math
from math import sin,cos,radians,pi,sqrt
import numpy as np
from attach import root
W=root/'cache'
E=root/'output/Edit'
def V(*arg):return np.array(arg,dtype='f')
def unit(x):return np.asarray(x,dtype='f')/np.linalg.norm(x)
def mix(a,b,p):return np.array(a)*(1-p)+np.array(b)*p
def ease(s):return s*s*(3-2*s)
def sat(x):return max(0,min(1,x))
def ramp(a,b,p):return ease(sat((p-a)/(b-a)))
def start(w=3840,h=2160,t=0,mode=0,u=.4,dur=10):
    f=np.zeros((56,4),dtype='<f4')
    f[0]=w,h,t,mode
    f[1]=u,dur,1.,1.
    f[11]=1.93,.23,-.11,.41
    f[20]=1.,1.,0,0
    f[24]=.107,.101,.26,1.08
    f[25]=.006,0,0,0
    lens(f,(10,6,-4),target=(0,.65,0))
    return f
def lens(f,eye=None,target=(0,.65,0),fov=34,roll=0,offset=(0,0),power=0,sun=(.77,.31,-.45),fill=(.066,.113,.18),orbit=None):
    if orbit is not None:
        az,el,r=orbit
        a,e=radians(az),radians(el)
        eye=V(cos(e)*cos(a),sin(e),cos(e)*sin(a))*r+np.array(target)
    up=V(0,1,0)
    fwd=unit(np.array(target)-np.array(eye))
    right=unit(np.cross(fwd,up))
    top=unit(np.cross(right,fwd))
    r=radians(roll)
    f[2]=*eye,math.tan(radians(fov*.5))
    f[3,:3]=cos(r)*right+sin(r)*top
    f[4,:3]=-sin(r)*right+cos(r)*top
    f[5,:3]=fwd
    sun=unit(sun);f[6]=*sun,power
    f[7,:3]=fill
    f[8,:3]=unit(np.cross(up,sun))
    f[9,:3]=unit(np.cross(sun,f[8,:3]))
    f[10]=*offset,0,1
def body(f,number,x,y,radius,tilt=0,lat=0,spin=0,sun=(-.82,.35,-.23),slot=0):
    """Projected center and radius measured in half screen heights."""
    i=14+3*slot
    k=f[2,3]
    a,b=map(radians,(tilt,lat))
    f[i]=x*k,y*k,1.,k*radius/math.sqrt(1+radius*radius*k*k)
    f[i+1]=sin(a)*cos(b),cos(a)*cos(b),sin(b),spin
    f[i+2]=*unit(sun),number
if __name__=='__main__':
    from attach import mount
    import sys
    mount()
    if not (E/'maps/paths.bin').exists():np.zeros(8,dtype='f').tofile(E/'maps/paths.bin')
    w=int(sys.argv[1]) if len(sys.argv)>1 else 1920
    x=[]
    for b in [3,4,1,6,5,7]:
        f=start(w,w*9//16)
        lens(f,orbit=(-24,32,13),roll=-17,offset=(.59,-.16),power=1.45,sun=(.28,.52,-.81))
        body(f,b,-.83,.28,1.28 if b!=4 else .72,tilt=-21,lat=-24,spin=.50,sun=(.68,.44,-.40))
        f[12]=1.36,.71,.37,.016
        x.append(f)
    np.asarray(x).tofile(W/'test.bin')
