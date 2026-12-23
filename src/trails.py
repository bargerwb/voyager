"""Make continuous ribbons through NASA/JPL samples. The brightest points move in time."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from datetime import datetime
from attach import root, mount
import json,functools
A=root/'inputs/assets'
def jd(value):return (datetime.fromisoformat(value)-datetime(2000,1,1)).total_seconds()/86400+2451544.5
def load(key):
    a=np.load(A/(key+'.npz'))['pos'].copy()
    a[:,0]-=2443376.5
    # JPL ecliptic Z becomes world up. Preserve handedness.
    return a[:,[1,3,2,0]]*[1,1,-1,1]
def spline(key):
    a=load(key)
    return PchipInterpolator(a[:,3],a[:,:3],axis=0,extrapolate=False)
@functools.cache
def jovian(): return spline('jupiter')
@functools.cache
def flyby_center():
    a=load('flyby')
    return float(a[np.argmin(np.linalg.norm(a[:,:3],axis=1)),3])
def jove_offset(t):
    # Sun-frame displacement relative to the instant of closest approach.
    return (jovian()(t)-jovian()(flyby_center()))*(149597870.7/71492.)
def bundle():
    records=[]; groups={}
    def line(pos,kind,radius,hue=0,alpha=1.):
        a=np.concatenate((pos[:-1],pos[1:],np.tile([kind,radius,hue,alpha],(len(pos)-1,1))),axis=1)
        records.extend(a)
    def point(position,kind,radius,hue,alpha):
        a=np.r_[position,0];records.append(np.r_[a,a,kind,radius,hue,alpha])
    def end(name,start):groups[name]=[start,len(records)-start]
    for name in ('tour','far'):
        start=len(records)
        for k,rad in enumerate([1,5.2,9.54,19.2,30.1]):
            phi=np.linspace(0,np.pi*2,512)
            pos=np.column_stack((np.cos(phi),phi*0,np.sin(phi),phi*0))*rad
            line(pos,0,.51,k,.52 if name=='tour' else .22)
        for j,key in enumerate(['one','two']):
            a=load(key)
            if name=='tour':a=a[a[:,3]<=4900.]
            line(a,1,1.45,j,1.)
            point([0,0,0],3,2.4,j,1.)
        point([0,0,0],4,5.,0,1.)
        if name=='tour':
            for k in range(5):point([0,0,0],2,[2.2,5.1,4.1,3.4,3.4][k],k,1.)
        end(name,start)
    for group,keys,rad,stretch in [('gravity',['flyby'],71492,1),('part',['fork1','fork2'],60268,1)]:
        start=len(records)
        for j,key in enumerate(keys):
            a=load(key)
            a[:,:3]*=149597870.7/rad
            if group=='gravity':
                drift=jove_offset(a[:,3])
                data=np.c_[drift,a[:,3]]
                line(data,0,1.22,1,.45)
                a[:,:3]+=drift
            t=np.linspace(0,1,len(a))
            dist=np.argmin(abs(a[:,3]-flyby_center())) if group=='gravity' else np.argmin(np.linalg.norm(a[:,:3],axis=1))
            a[:,3]=(t-t[dist])+.5
            line(a,1,1.34,j,1)
            point([0,0,0],3,2.64,j,1.)
        end(group,start)
    where=mount()/'Edit/maps'
    v=np.array(records,dtype='<f4')
    assert v.shape[1]==12 and np.isfinite(v).all()
    v.tofile(where/'paths.bin')
    (where/'paths.json').write_text(json.dumps(groups))
    print(v.shape,groups)
if __name__=='__main__':bundle()
