"""Inspect changing light at projection cadence. This is an editorial check for
jumps, pumping and abrupt reversals, not a medical or flash-safety test."""
from film import *
from scipy import signal,ndimage
from collections import deque
P=root/'data/proof'
def inspect(src,name):
    c,b,k=timeline()
    v=probe(src)
    assert int(v['nb_frames'])==framecount(c)
    w,h=192,108
    stream=['ffmpeg','-nostdin','-hwaccel','videotoolbox','-v','error','-xerror','-i',src,'-map','0:v:0','-an',
            '-vf',f'scale={w}:{h}:in_color_matrix=bt709:flags=area,format=gray','-fps_mode','passthrough','-f','rawvideo','pipe:1']
    frames=deque(maxlen=11)
    rows=[]
    with sp.Popen(stream,stdout=sp.PIPE) as proc:
        for i in range(framecount(c)):
            z=np.frombuffer(proc.stdout.read(w*h),dtype=np.uint8)
            assert len(z)==w*h
            x=z.astype('f')/255.
            if i in k:frames.clear()
            prev=frames[-1] if frames else x
            d=x-prev
            reversal=0.;updown=0.;big=0.
            if len(frames)>=10:
                low=frames[-10];mid=frames[-5]
                height=np.minimum(mid-low,mid-x)
                fall=np.minimum(low-mid,x-mid)
                r=np.maximum(height,fall)
                reversal=float((r>.18).mean())
                updown=float(abs((mid-.5*low-.5*x).mean()))
                big=float((r>.32).mean())
            rows.append([x.mean(),np.mean(abs(d)),abs(d.mean()),(abs(d)>.16).mean(),reversal,updown,big,(x>.97).mean()])
            frames.append(x)
        assert len(proc.stdout.read(1))==0 and proc.wait()==0
    m=np.array(rows,dtype='f')
    np.save(W/(name+'-light.npy'),m)
    def peaks(col,minspace=21):
        pts=signal.find_peaks(m[:,col],distance=minspace)[0]
        return sorted(pts,key=lambda i:-m[i,col])
    def point(i,col):
        offset=5 if col in (4,5,6) else 0
        return [round(float((i-offset)/float(FPS)),3),SHOTS[bisect.bisect_right(k,i)-1][1],round(float(m[i,col]),4)]
    ranked={}
    for col,key in enumerate(['brightness','motion','step','one_frame_area','reversal_area','reversal','strong_reversal','near_white']):
        ranked[key]=[point(i,col) for i in peaks(col)[:8]]
        print(key,ranked[key][:4],flush=True)
    shotInfo=[]
    for (a,s),u,v in zip(SHOTS,k,k[1:]):
        part=m[u:v]
        shotInfo.append(dict(shot=s,start=u,end=v,mean=round(float(part[:,0].mean()),3),
                    max_step=round(float(part[:,2].max()),4),max_reversal=round(float(part[:,5].max()),4),
                    max_reversal_area=round(float(part[:,4].max()),4)))
    print('Review',[(x['shot'],x['max_step'],x['max_reversal'],x['max_reversal_area']) for x in shotInfo if x['max_step']>.039 or x['max_reversal']>.10 or x['max_reversal_area']>.17],flush=True)
    (P/(name+'-light.json')).write_text(json.dumps(dict(frames=len(m),ranked=ranked,shots=shotInfo),indent=2))
if __name__=='__main__':
    import argparse
    arg=argparse.ArgumentParser()
    arg.add_argument('name')
    arg.add_argument('--file')
    a=arg.parse_args();mount()
    src=E/a.file if a.file else cache/(a.name+'.mov')
    assert src.is_file()
    inspect(src,a.name)
