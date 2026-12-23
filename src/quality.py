from film import *
import cv2 as cv
import subprocess as sp
def movie(src,proofname,indices,cols=4,size=352):
    w=320;h=180
    c,b,k=timeline()
    v=probe(src)
    num=int(v['nb_frames'])
    cmd=['ffmpeg','-nostdin','-loglevel','error','-xerror','-hwaccel','videotoolbox','-i',src,'-map','0:v:0','-an','-vf',f'scale={w}:{h}:in_color_matrix=bt709:flags=area,format=bgr24','-fps_mode','passthrough','-f','rawvideo','-']
    sample=sorted(set(indices))
    assert min(sample)>=0 and max(sample)<num
    cells={}
    prev=None
    metrics=[]
    with sp.Popen(cmd,stdout=sp.PIPE) as f:
        for n in range(num):
            data=f.stdout.read(w*h*3)
            if len(data)!=w*h*3:raise RuntimeError((n,len(data),num))
            frame=np.frombuffer(data,dtype=np.uint8).reshape(h,w,3)
            if n in sample:cells[n]=frame
            y=cv.cvtColor(frame,cv.COLOR_BGR2GRAY)
            diff=0. if prev is None else cv.absdiff(y,prev).mean()
            metrics.append((y.mean(),diff,(y>=250).mean(),(y<6).mean(),int(y.max())))
            prev=y
        assert len(f.stdout.read())==0 and f.wait()==0
    m=np.array(metrics)
    np.save(W/(proofname+'_metrics.npy'),m.astype('f'))
    rows=math.ceil(len(sample)/cols);height=round(size*9/16)
    pic=np.zeros((rows*height,cols*size,3),np.uint8)
    for i,n in enumerate(sample):
        j,l=divmod(i,cols)
        pic[j*height:(j+1)*height,l*size:(l+1)*size]=cv.resize(cells[n],(size,height),interpolation=cv.INTER_CUBIC)
    cv.imwrite(str(W/(proofname+'.jpg')),pic,[cv.IMWRITE_JPEG_QUALITY,95])
    print('frames',num,'max clipped fraction',m[:,2].max(),'black',np.sum(m[:,4]<8),'repeats',sum(m[:,1]<.01))
    if num==framecount(c):
        mask=np.ones(len(m),bool);mask[k[:-1]]=False
        print('top noncut deltas',[(i,round(m[i,1],2)) for i in np.argsort(m[:,1]*mask)[-10:]])
        for i,(start,end) in enumerate(zip(k,k[1:])):
            st=m[start+1:end]
            print(SHOTS[i][1], 'Δ',round(m[start,1],2),'min/mean/max luminance',tuple(np.round([min(st[:,0]),np.mean(st[:,0]),max(st[:,0])],1).tolist()), 'max motion',round(max(st[:,1]),2),'slowest',round(min(st[:,1]),2))
    else:
        for t in range(0,num,144):
            print('test',t//144,'Δcut',round(m[t+60,1],2),'max motion',round(max(np.delete(m[t+1:t+144,1],59)),2),'brightness',np.round(m[t:t+144:36,0],1))
    return m
if __name__=='__main__':
    c,b,k=timeline()
    if sys.argv[1]=='trial':
        movie(cache/'proof1.mov','motion',[i*144+j for i in range(7) for j in [14,56,62,129]])
    else:
        movie(Path(sys.argv[1]),'master',[s+round((e-s)*p) for s,e in zip(k,k[1:]) for p in [.1,.55,.90]],3,384)
