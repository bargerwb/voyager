"""Extract the recording's tempo, beat phase, bar changes and active musical bands.
Reads a local master once and never writes into it. No internet services."""
from pathlib import Path
import numpy as np,subprocess as sp,hashlib,json,sys
from scipy import signal,ndimage,fft
from attach import root
N=root/'data'
def decode(src,rate=48000):
    b=sp.check_output(['ffmpeg','-v','error','-nostdin','-i',str(src),'-map','0:a:0','-ar',str(rate),'-ac','2','-f','f32le','pipe:1'])
    return np.frombuffer(b,dtype='<f4').reshape(-1,2)
def db(x):return 20*np.log10(1e-8+np.abs(x))
def color_runs(y,rate,hop,win):
    F=np.fft.rfftfreq(win,1/rate)
    bands=[(24,71),(71,124),(124,245),(245,490),(490,970),(970,1900),(1900,4100),(4100,7500),(7500,11600)]
    filters=np.asarray([(F>=lo)&(F<hi) for lo,hi in bands],dtype='f')
    window=np.hanning(win).astype('f')
    steps=np.lib.stride_tricks.sliding_window_view(np.pad(y,[win//2,win//2]),win)[::hop]
    e=[]
    for a in range(0,len(steps),400):
        s=np.square(abs(fft.rfft(steps[a:a+400]*window,axis=1,workers=2)))*5.3333/win**2
        e.append(s@filters.T)
    return np.array(np.vstack(e))
def normalized(x):
    return (x-np.percentile(x,5,axis=0))/np.maximum(.000001,np.percentile(x,95,axis=0)-np.percentile(x,5,axis=0))
def summary(src,persist=True):
    y=decode(src)
    rate=24000
    duration=len(y)/48000
    z=signal.resample_poly(y,1,2,axis=0)
    mono=z.mean(1);side=z[:,0]-z[:,1]
    hop=120
    sec=hop/rate
    energy=color_runs(mono,rate,hop,1440);sides=color_runs(side,rate,hop,1440)
    time=np.arange(len(energy))*sec
    bass=color_runs(mono,rate,hop,4096)
    energy[:,:2]=bass[:,:2]
    percussive=np.maximum(np.diff(np.log(1+energy*1600.),n=1,axis=0,prepend=0.),0)
    percussive=ndimage.gaussian_filter1d(percussive,1.45,axis=0)
    # Favor drum transients, reducing the influence of melodic bass changes.
    attack=normalized(percussive).clip(0,4)@np.array([1.,1.4,.87,.66,.49,.44,.6,.8,.45])
    attack=np.maximum(0,attack-ndimage.uniform_filter1d(attack,47))
    # Phase concentration of all onsets. Verify the strongest tempo around the release tempo.
    candidates=np.arange(117.,123.01,.01)
    indices=signal.find_peaks(attack,distance=12,prominence=max(1.e-5,np.percentile(attack,70)))[0]
    weights=np.sqrt(attack[indices]); times=time[indices]
    harmonic=np.exp(2j*np.pi*times[:,None]*candidates/60)
    salience=abs(weights@harmonic)+.61*abs(weights@harmonic**2)+.19*abs(weights@harmonic**4)
    bpm=candidates[np.argmax(salience)]
    actual=60./bpm
    # Fold and locate onset maxima. Inspect the phase plot before choosing the downbeat.
    def fold(v,period,top=6):
        nb=round(period/.001)
        x=np.bincount((time/period*nb).astype(int)%nb,weights=v,minlength=nb)
        x=ndimage.gaussian_filter1d(x,6,mode='wrap')
        peaks=signal.find_peaks(np.tile(x,3),distance=42)[0]
        peaks=peaks[(peaks>=nb)&(peaks<2*nb)]-nb
        return [(round((i+.5)*period/nb,4),round(float(x[i]/x.max()),3)) for i in sorted(peaks,key=lambda i:-x[i])[:top]]
    beats=fold(attack,actual)
    low=fold(percussive[:,0]+percussive[:,1],actual)
    high=fold(percussive[:,6:].sum(axis=1),actual)
    first=low[0][0]
    if first>actual*.75:first-=actual
    grid=first+np.arange(int((duration-first)/actual)+1)*actual
    # Independent timing estimate from the strongest attack close to each beat.
    points=[]
    for i,g in enumerate(grid):
        idx=np.where(np.abs(time-g)<.050)[0]
        if len(idx):
            k=idx[np.argmax(attack[idx])]
            if attack[k]>np.percentile(attack,85):points.append((i,time[k],attack[k]))
    points=np.asarray(points)
    if len(points)>60:
        coeff=np.polyfit(points[:,0],points[:,1],1,w=points[:,2]**.5)
        offset=points[:,1]-np.polyval(coeff,points[:,0]);trim=np.abs(offset)<.025
        period,phase=np.polyfit(points[trim,0],points[trim,1],1,w=points[trim,2]**.5)
        bpm=60./period
        grid=phase+np.arange(len(grid))*period
        fit=dict(samples=int(trim.sum()),median_error_ms=round(float(1000*np.median(np.abs(points[trim,1]-grid[points[trim,0].astype(int)]))),2),blocks=[])
        for a in np.arange(0,duration-4,20.):
            w=(points[:,1]>a)&(points[:,1]<a+20.)&trim
            if w.sum()>0:fit['blocks'].append([float(a),round(float(np.median(points[w,1]-grid[points[w,0].astype(int)])*1000),2)])
    else:
        period,phase=actual,first
        fit={'samples':len(points)}
    # Bar novelty from relative spectrum, stereo width, pulse density and level.
    X=np.c_[10*np.log10(energy+1e-9),10*np.log10(sides+1e-9),percussive]
    X=np.clip(normalized(X),-.15,1.4)
    f=np.vstack((np.zeros((1,X.shape[1])),np.cumsum(X,axis=0)))
    feat=[]
    for v in grid:
        l,r=np.clip(np.round(np.array([v,v+period])/sec).astype(int),0,len(X))
        feat.append((f[r]-f[l])/max(1,r-l))
    feat=np.array(feat)
    scores=np.zeros(len(grid))
    for n in [2,4,8,16]:
        for k in range(n,len(feat)-n):
            scores[k]+=np.linalg.norm(feat[k:k+n].mean(0)-feat[k-n:k].mean(0))/sqrt_const(n)
    off=np.array([np.sum(scores[i::4]**2) for i in range(4)])
    print('original',src.name,'duration',duration,'BPM',round(float(bpm),6),'phase',round(float(phase),5),'timing fit',fit)
    print('rhythmic peaks',beats,'bass',low,'top',high,'bar phases',np.round(off/np.max(off),3))
    mc=signal.find_peaks(scores,distance=6)[0]
    peaks=sorted(sorted(mc,key=lambda k:-scores[k])[:24])
    print('candidate changes',[(int(i),round(float(grid[i]),2),round(float(scores[i]),2)) for i in peaks])
    result={'source_audio_bytes':src.stat().st_size,'sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'duration':duration,'bpm':float(bpm),'beat':float(phase),'status':'measured, review arrangement','fit':fit,'phrases':[]}
    power=np.stack((energy[:,0:2].sum(1),energy[:,2:5].sum(1),energy[:,5:7].sum(1),energy[:,7:].sum(1),sides.sum(1)*.25),axis=1)
    for i,g in enumerate(grid[::16]):
        vol=10*np.log10(np.mean(power[(time>=g)&(time<g+period*16)],axis=0)+1e-10)
        print(round(float(g),2),'to',round(float(min(g+16*period,duration)),2),'low / mid / presence / air / stereo',np.round(vol,1))
        result['phrases'].append([round(float(g),4),*np.round(vol,2).tolist()])
    result['changes']=[round(float(grid[i]),4) for i in peaks]
    if not persist:return result
    (N/'analysis.json').write_text(json.dumps(result,indent=2))
    energy48=np.interp(np.arange(0,duration,1/48),time,ndimage.gaussian_filter1d(np.clip(normalized(attack),0,1),5.))
    np.save(N/'impulses.npy',energy48.astype('f'))
    return result
def sqrt_const(n):return (n*.25)**.17
if __name__=='__main__':
    src=Path(sys.argv[1])
    print('Only analyzing. Editorial clock is written separately.')
    summary(src)
