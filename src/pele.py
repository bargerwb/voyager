"""Pele. Use the USGS map on the globe and a separate 3D interpretation
of the 15 x 10 km lava lake at its southern margin for the low pass.
All distances are in kilometers. The local relief is invented, not a DEM."""
import numpy as np
import cv2 as cv
from prep import T,A,save,tex
from scipy.ndimage import gaussian_filter
n=2048
extent=132.
step=extent/n
axis=(np.arange(n,dtype='f')-n/2+.5)*step
x,z=np.meshgrid(axis,axis)
rand=np.random.default_rng(19790305)
def smooth(a,b,q):
    t=np.clip((q-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)
def noise(freq):
    a=rand.standard_normal((freq,freq),dtype='f')
    return cv.resize(a,(n,n),interpolation=cv.INTER_CUBIC)
def octave(f,k,decay):
    return sum(noise(min(n,f*2**i))*decay**i for i in range(k))
def bake():
    warp1=octave(8,6,.52); warp2=octave(12,6,.54)
    fault=octave(38,5,.49); detail=octave(128,5,.58)
    spine=octave(11,7,.52)
    boundary=np.hypot((x-1.9-.24*z+.25*warp1)/7.5,(z+3.65+.41*warp2)/4.98)
    d=boundary+.040*fault+.023*detail+.055*np.cos(.45*x-.38*z)
    rim=smooth(.965,1.05,d)
    rough=.5*noise(8)+.28*noise(15)
    # Stepped basin walls and dark, broken crust, with the vent at (0,0).
    bowl=(1.-smooth(1.,1.57,d))*(.84+.24*spine+.16*detail+.20*rough)
    bowl=np.maximum(0,bowl)
    ridge=np.exp(-np.abs(spine+.25*warp2)*1.65)
    face=np.abs(octave(13,6,.48))
    hills=(.94*ridge+.30*face+.23*spine+.15*detail)
    cliff1=np.exp(-((z+12.+x*.41+1.4*warp1)/2.91)**2)*np.exp(-((x-6.)/17.)**2)*1.92
    cliff2=np.exp(-((x+13.-.29*z+1.57*warp2)/3.1)**2)*np.exp(-((z+2.)/14.)**2)*1.70
    back=np.exp(-((z+30.+.20*x+4.4*warp2)/7.3)**2)*(2.6+.62*noise(13))
    shelf=smooth(5.1,10.1,np.hypot(x,z+1.))*(1.-.81*np.exp(-np.abs(z-8.)*.35))
    mass=(.61+hills*.48*(.3+.72*shelf)+shelf*(cliff1+cliff2+back)*(.82+.49*ridge+.09*detail))
    mass-=.27*smooth(1.,18.,z)*np.exp(-(x/21.)**2)
    high=np.clip(mass+bowl+.05*fault,.048,5.1)
    h=high*rim+.011*detail*(1.-rim)
    h=h*.95+np.round(h*9.)/9*.05
    h-=(x*x+z*z)/(2.*1821.46)
    nz,nx=np.gradient(gaussian_filter(h,.72),step,step)
    # Ray to a grazing sun. Compute long shadows and local sky exposure.
    horizon=np.full_like(h,-4)
    cavity=np.zeros_like(h)
    for i in np.unique(np.round(np.geomspace(1,305,53)).astype(int)):
        u,v=-i,-round(.56*i)
        diff=(np.roll(h,(v,u),(0,1))-h)/(np.hypot(u,v)*step)
        np.maximum(horizon,diff,out=horizon)
    for radius in [2.,5.,14.,32.]:
        cavity+=np.clip((cv.GaussianBlur(h,(0,0),radius)-h)/step/radius,-.43,.92)
    ao=np.exp(-.63*np.maximum(0,cavity))
    sunlight=1.-smooth(.31,.46,horizon)
    geo=np.stack((h,nx,nz,d),-1).astype('f')
    info=np.stack((sunlight,ao,smooth(-2.35,2.35,rough+fault*.46+detail*.27),smooth(-2.55,2.55,warp2+spine*.22+detail*.55)),-1)
    print('caldera area',np.sum(d<1.)*step**2,'min max',float(h.min()),float(h.max()),'vent',geo[n//2,n//2])
    save('reliefC',geo,True)
    save('strataC',np.rint(np.clip(info,0.,1.)*255).astype('u1'))
if __name__=='__main__':
    if not (T/'ioC.tex').exists():
        save('ioC',tex('Io_Galileo_SSI_Global_Mosaic_ClrMerge_1km.tif'))
    bake()
