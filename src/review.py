import subprocess as sp
from attach import mount,root
from camera import *
import cv2 as cv
from pathlib import Path
import time
def draw(samples,name,width=704,cols=2,aa=4,proof=False,measure=False):
    mount()
    assert name.isidentifier()
    x=np.stack(samples).astype('<f4')
    assert np.isfinite(x).all() and x.shape[1:]==(56,4)
    w,h=x[0,0,:2].astype(int)
    path=W/(name+'.bin')
    x.tofile(path)
    dest=(root/'data/proof' if proof else W)/(name+'.jpg')
    n=len(x);r=math.ceil(n/cols);size=(width,round(width*h/w/2)*2)
    pic=np.zeros((r*size[1],cols*size[0],3),'u1')
    with sp.Popen([W/'renderE',E/'maps',W/'filmE.metal',path,str(aa)],stdout=sp.PIPE) as a:
        with sp.Popen(['ffmpeg','-v','error','-nostdin','-f','rawvideo','-pix_fmt','p010le','-s',f'{w}x{h}','-r','24','-i','pipe:0','-vf',f'scale={size[0]}:{size[1]}:in_color_matrix=bt709:flags=lanczos','-pix_fmt','bgr24','-f','rawvideo','pipe:1'],stdin=a.stdout,stdout=sp.PIPE) as b:
            a.stdout.close()
            for i in range(n):
                frame=np.frombuffer(b.stdout.read(size[0]*size[1]*3),np.uint8).reshape(size[1],size[0],3)
                j,k=divmod(i,cols)
                pic[j*size[1]:(j+1)*size[1],k*size[0]:(k+1)*size[0]]=frame
                if measure:
                    y=cv.cvtColor(frame,cv.COLOR_BGR2GRAY)
                    print(i,np.percentile(y,[10,50,95,99.9]),'white',round(float((y>251).mean()),5))
            assert b.wait()==0
        assert a.wait()==0
    assert cv.imwrite(str(dest),pic,[cv.IMWRITE_JPEG_QUALITY,95])
    print(dest)
def recordtest():
    seq=[]
    for mode,sc,ox,oy,ang,inc,az in [(1,.058,.63,.21,12,74,.30),(1,.52,.34,.12,-18,48,.52),(2,1.17,.0,.0,-7,21,-.88),(2,.104,.375,-.722,-12,13,-.83),(1,.28,.0,-.373,-6,25,-.93),(3,1.,0.,0.,0,0,0)]:
        f=start(3840,2160,10,mode,.81)
        f[22]=0,0,radians(ang),radians(inc)
        f[23]=sc,ox,oy,0
        f[26]=az,-.16,2.1 if mode==1 else .37,.3
        f[27,0]=.65
        f[11,3]=.02
        if mode==3:f[22]=.22,0,2.2,1.59
        seq.append(f)
    draw(seq,'macro',measure=True)
if __name__=='__main__':recordtest()
