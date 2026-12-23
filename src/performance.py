"""Transient and pitch cues. Isolate rhythmic accents in the actual stereo record.
The lattice follows the measured beat. An event must have energy in the
corresponding band. Silence, rests, dropouts and the last fade remain quiet."""
from film import *
from score import color_runs,decode
from scipy import ndimage,signal,fft
import numpy as np

N=root/'data'
def smooth(lo,hi,v):
    x=np.clip((v-lo)/(hi-lo),0.,1.)
    return x*x*(3.-2.*x)

def analyze():
    c=configuration()
    src=root/'inputs/track.webm'
    assert digest(src)==c['sha256']
    samples=decode(src)
    assert len(samples)==round(c['duration']*48000)
    st=signal.resample_poly(samples,1,2,axis=0)
    x=st.mean(1)
    # Energy changes at 5 ms, tonal colour at 10 ms. Divide analysis windows
    # into small blocks to keep the production machine responsive.
    energy=color_runs(x,24000,120,1152)
    power=np.column_stack((energy[:,:2].sum(1),energy[:,2:6].sum(1),energy[:,6],energy[:,7:].sum(1)))
    levels=10*np.log10(np.maximum(power,1.e-11))
    tick=np.arange(len(energy))*.005
    period=60/c['bpm']
    attacks=np.arange(.1418,c['duration']-.12,period*.25)
    k=np.arange(len(attacks))
    where=np.rint(attacks*200).astype(int)
    context=levels[where[:,None]+np.arange(-16,21)]
    before=np.mean(context[:,4:12],axis=1)
    after=np.mean(context[:,17:26],axis=1)
    bump=after-before
    # Find actual onsets near the metrical grid, avoiding gain-driven fake hits.
    diff=ndimage.gaussian_filter1d(np.maximum(0,np.diff(np.log1p(power*3400.),axis=0,prepend=0.)),1.48,axis=0)
    stamps=where[:,None]+np.arange(-4,5)
    loc=tick[(np.argmax(diff[stamps]-.002*np.abs(np.arange(-4,5))[None,:,None],axis=1)-4)+where[:,None]]
    loc=attacks[:,None]+np.clip(loc-attacks[:,None],-.013,.015)
    kick=smooth(-58.,-39.,after[:,0])*smooth(5.,17.,bump[:,0])*(k%4==0)
    kick*=.33+.38*smooth(-45.,-21.,after[:,0])+.29*smooth(-22.,-11.,after[:,0])
    snare=smooth(-31.9,-22.1,after[:,2])*smooth(2.,9.,bump[:,2])*(k%8==4)
    hat=smooth(-48.,-30.,after[:,3])*smooth(4.,15.,bump[:,3])
    # Recover spectral envelopes for individual instrumental lines.
    window=np.hanning(2880).astype('f')
    centers=np.geomspace(34.,9900.,17)
    freq=np.fft.rfftfreq(4096,1./24000)
    band=np.array([(freq>=u)&(freq<v) for u,v in zip(centers,centers[1:])],dtype='f')
    win=np.lib.stride_tricks.sliding_window_view(np.pad(x,(1440,1440)),len(window))[::240]
    rows=[];centroid=[]
    midband=(freq>152)&(freq<2150)
    for j in range(0,len(win),256):
        g=win[j:j+256]
        spec=np.abs(fft.rfft(g*window,n=4096,axis=1,workers=2))**2/(len(window)**2/5.3333333)
        rows.append(spec@band.T)
        tonal=spec[:,midband]
        centroid.extend((tonal@np.log2(freq[midband]))/np.maximum(1.e-12,tonal.sum(1)))
    wave=np.vstack(rows)
    peak=np.sqrt(wave)
    env=np.clip((peak/(np.quantile(peak,.965,axis=0)+1.e-6))**.67,0.,1.)
    env=ndimage.gaussian_filter1d(env,3.6,axis=0)
    color=np.clip((np.array(centroid)-np.log2(230.))/2.48,0.,1.)
    color=ndimage.gaussian_filter1d(color,5.5)
    diff=np.maximum(0,peak[4:]-peak[:-4])
    impulse=np.vstack([np.zeros((4,16)),diff])
    hits=np.rint(attacks*100).astype(int)
    spectral=np.maximum(.0,wave[hits+5]-wave[hits-5])**.5
    notes=np.argmax(spectral[:,4:12]/np.maximum(1.e-7,np.quantile(spectral[:,4:12],.80,axis=0)),axis=1)/7.
    onset=impulse[hits[:,None]+np.arange(-1,8),5:12].sum(axis=2).max(axis=1)
    pick=smooth(.009,.070,onset)*smooth(-51.,-28.,after[:,1])*(.56+.44*smooth(-1.6,6.4,bump[:,1]))
    pick*=np.where(k%4==0,.46,1.)
    pick*=np.where((attacks>=136.24)&(attacks<144.25),.24,1.)
    # Refine an arpeggio when its part is exposed, preserving its sung pitches.
    harp=np.array(json.loads((N/'harp.json').read_text()))
    hi=np.rint((harp[:,0]-attacks[0])*4./period).astype(int)
    assert np.max(abs(attacks[hi]-harp[:,0]))<.012
    pick[hi]=.49+.51*smooth(-36.,-19.,harp[:,2])
    notes[hi]=np.clip(np.log2(harp[:,1]/210.)/2.58,0.,1.)
    loc[hi,1]=harp[:,0]
    weights=np.column_stack((kick,snare,hat,pick))
    groups={}
    for n,slot,j in [('low',0,0),('back',1,2),('top',2,3),('note',3,1)]:
        valid=weights[:,slot]>(.085 if slot!=3 else .166)
        stamp=loc[valid,j]
        pitch=notes[valid] if slot==3 else np.mod(k[valid]*.30901699,1.)
        if slot==3:
            pitch+=.085*np.sin(k[valid]*2.399963)
            pitch=np.clip(pitch,.02,.98)
        groups[n]=np.column_stack((stamp,weights[valid,slot],pitch,k[valid]))
    # Independent ringdown, used throughout the movie for local reflections.
    ts=np.arange(len(env))*.01
    control=np.zeros((len(env),4),dtype='f')
    for i,n in enumerate(['low','back','top','note']):
        for start,w,_,_ in groups[n]:
            a=max(0,int(100*start)-6);b=a+77
            t=ts[a:b]-start
            decay=[.136,.116,.067,.089][i]
            rise=smooth(-.022,.021,t)
            response=rise*np.exp(-np.maximum(t-.021,0.)/decay)
            control[a:b,i]=np.maximum(control[a:b,i],w*response)
    a=st[::240]
    left,right=(ndimage.gaussian_filter1d(np.abs(u),8) for u in a.T)
    pan=(left-right)/np.maximum(.001,left+right)
    pan=np.clip(ndimage.gaussian_filter1d(pan,12)*2.55,-1,1)
    amp=np.clip((env[:,3:12].mean(1)-.12)/.61,0.,1.)
    energy=ndimage.gaussian_filter1d(amp,8)
    mixed=np.column_stack((ts,control,(ts-c['beat'])/period,energy,color,pan,env))
    assert mixed.shape[1]==25 and np.isfinite(mixed).all()
    print('Event totals',[(n,len(v)) for n,v in groups.items()])
    for j in [0,32,56,80,88,96,128,136,144,160,182,192,208,216]:
        print(j,'low/back/top/note',[(len(z),round(float(z[:,1].mean()),2) if len(z) else 0) for z in (v[(v[:,0]>=j)&(v[:,0]<j+8)] for v in groups.values())])
    with (N/'performance.npz').open('xb') as f:
        np.savez(f,drive=mixed.astype('f'),grid=attacks.astype('f'),**groups)
    report={n:dict(total=len(v),first=float(v[0,0]),last=float(v[-1,0]),median=float(np.median(v[:,1]))) for n,v in groups.items()}
    (N/'proof/score-events.json').write_text(json.dumps(dict(events=report,harp=len(hi),timing_sha256=c['sha256']),indent=2))

@functools.cache
def bank():
    with np.load(N/'performance.npz') as z:return {k:z[k] for k in z.files}

def apply(x,c):
    """Add per-event data to each shutter sample, with the original song as clock."""
    cues=bank()
    t=x[:,0,2].astype('f8')
    assert x.shape[1:]==(56,4)
    tab=cues['drive']
    value=np.array([np.interp(t,tab[:,0],col) for col in tab[:,1:].T],dtype='f').T
    x[:,40:42]=value[:,:8].reshape(-1,2,4)
    x[:,51:55]=value[:,8:].reshape(-1,4,4)
    for n,slot,depth in [('low',42,2),('back',44,1),('top',45,1),('note',46,5)]:
        events=cues[n]
        idx=events[:,0].searchsorted(t+.00002,side='right')-1
        for k in range(depth):
            safe=np.maximum(idx-k,0)
            age=t-events[safe,0]
            data=events[safe].copy()
            data[:,0]=np.clip(age,0.,20.)
            data[(idx<k)|(age>1.8)]=[8.,0.,0.,0.]
            x[:,slot+k]=data
    b=boundaries(c)
    x[:,55,0]=np.searchsorted(b,t+.000015,side='right')-1
    # Score-responsive print effects are localized. No on/off exposure changes.
    x[:,55,1]=1.
    # Project the actual feed of the high gain antenna. The camera basis,
    # off-axis frustum and origin match the rasterized spacecraft.
    aim=np.einsum('ijk,ik->ij',x[:,3:6,:3],np.array([0.,1.965,0.])-x[:,2,:3])
    uv=aim[:,:2]/(np.maximum(.1,aim[:,2:])*x[:,2,3:])+x[:,10,:2]
    x[:,55,2:]=np.where(((x[:,6,3]>0)&(aim[:,2]>.18))[:,None],uv,10.)
    assert np.isfinite(x).all() and x[:,55,0].max()<len(SHOTS)
    return x

if __name__=='__main__':analyze()
