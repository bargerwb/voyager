"""48 kHz project mix with a continuous music clock, hand-spaced phrases,
stereo-preserving center relief and a linked peak guard. No source is overwritten."""
from edit import *
from score import decode
from dialogue import CUES,stamp,script
from film import timeline
import soundfile as sf
from scipy import signal,ndimage
import subprocess as sp,sys,os
R=48000
def n(t):return int(round(t*R))
def g(db):return 10.**(db/20.)
def db(v):return 20.*np.log10(np.maximum(v,1e-10))
def second_order(x,shape,cut,order=2):
    return signal.sosfilt(signal.butter(order,cut,btype=shape,fs=R,output='sos'),x,axis=0).astype('f')
def envelope(x,ms):
    return np.sqrt(np.maximum(0,ndimage.uniform_filter1d(x*x,round(R*.001*ms))))
def weighted(w):
    a=signal.lfilter([1.53512485958697,-2.69169618940638,1.19839281085285],[1.,-1.69065929318241,.73248077421585],w,axis=0)
    a=signal.lfilter([1,-2,1],[1.,-1.99004745483398,.99007225036621],a,axis=0)
    return a
def lu(w):
    a=weighted(w).astype('f')
    e=a*a if a.ndim==1 else (a*a).sum(1)
    avg=ndimage.uniform_filter1d(e,n(.4),mode='constant')[n(.2):-n(.2):n(.1)]
    if len(avg)==0:avg=np.array([np.mean(e)])
    avg=avg[avg>1.1e-7]
    if len(avg)==0:return -80.
    avg=avg[avg>np.mean(avg)*.10]
    return -.691+10*np.log10(np.mean(avg))
def finish_edges(x,ms=12):
    u=x.copy();m=min(len(u)//2,round(ms*R*.001))
    f=np.sin(np.linspace(0,np.pi/2,m))**2
    u[:m]*=f
    u[-m:]*=f[::-1]
    return u
def voicepath(y,child=False):
    a=second_order(y,'highpass',88 if child else 65,2)
    if not child:
        # Keep consonants crisp without exaggerated sibilants.
        a+=.12*second_order(a,'bandpass',[1800,4150])
        s=second_order(a,'highpass',6250,2)
        deess=np.clip((db(envelope(s,12))+35.)/16.,0.,1.)
        a-=.44*deess*s
    lev=db(envelope(a,38))
    reduction=ndimage.uniform_filter1d(np.maximum(lev+20.,0.)*.53,n(.037))
    a*=g(-reduction)
    return a
def stereo_tails(vo):
    # Short low-level room return, without audible slap or noise in pauses.
    rng=np.random.default_rng(19770905)
    answer=np.repeat(vo[:,None],2,axis=1)
    for k in (0,1):
        seconds=np.arange(n(.47))/R
        impulse=rng.standard_normal(len(seconds))*np.exp(-seconds*15.8)
        impulse[:n(.021+.003*k)]=0
        impulse=second_order(impulse,'bandpass',[220.,6500.])
        impulse*=.041/np.linalg.norm(impulse)
        answer[:,k]+=signal.oaconvolve(vo,impulse.astype('f'))[:len(vo)]
    return answer
def addshape(target,start,stop,pre,release,amount):
    i=max(0,start-n(pre));j=min(len(target),stop+n(release))
    z=np.ones(j-i,'f')*amount
    if start>i:z[:start-i]*=np.sin(np.linspace(0,np.pi/2,start-i))**2
    if j>stop:z[stop-i:]*=np.cos(np.linspace(0,np.pi/2,j-stop))**2
    np.maximum(target[i:j],z,out=target[i:j])
def peaklimit(y,ceiling=-1.72):
    peak=np.max(np.abs(y),1)
    future=ndimage.maximum_filter1d(peak,size=n(.011),mode='nearest',origin=-n(.0045))
    gain=np.minimum(0,ceiling-db(future))
    gain=np.minimum(gain,ndimage.minimum_filter1d(gain,n(.085),origin=n(.042)))
    gain=ndimage.uniform_filter1d(gain,n(.00175))
    return y*g(gain[:,None]),-float(np.min(gain)),float(np.mean(gain<-.1))
def make(version):
    c,b,k=timeline()
    base=root/'inputs'
    assert version.isalnum()
    dest=E/version;dest.mkdir(exist_ok=False)
    song=decode(base/'track.webm').copy()
    assert len(song)==n(c['duration'])
    stems={letter:decode(base/f'voice/Narration-{letter}.wav').mean(1) for letter in ['A','B']}
    stems['Earth']=decode(base/'assets/greeting.wav').mean(1)
    cleaned={lab:voicepath(y,lab=='Earth') for lab,y in stems.items()}
    voice=np.zeros(len(song),dtype='f')
    duck=np.zeros_like(voice)
    placement=[];subs=[]
    end=0
    breaths={2:.315,3:.364,4:.306,7:.35,8:.31,11:.196,12:.307,16:.276,17:.297,
             18:.223,19:.294,21:.327,25:.35,27:.298,29:.27,31:.33}
    prev=None
    for j,(key,a,z,t,words) in enumerate(CUES):
        raw=cleaned[key][n(a):n(z)]
        raw=finish_edges(raw,11.)
        if j in breaths:
            # Tame pre-line breaths. Reach unity within the measured silence before speech.
            samples=n(breaths[j]); rampLen=n(.028)
            raw[:samples-rampLen]*=g(-6.8)
            raw[samples-rampLen:samples]*=g(np.linspace(-6.8,0.,rampLen))
        target=-17.85 if key=='Earth' else -17.45 if j in [0,22,23,24,33] else -16.15
        # Center panning places identical dialogue into both speakers.
        gain=target-lu(raw)-3.01
        x=raw*g(gain)
        st=n(conform(t,c));stop=st+len(x)
        assert st>end, (j,(st-end)/R)
        end=stop
        voice[st:stop]+=x
        active=np.flatnonzero(envelope(x,14)>g(-49))
        assert len(active)>0
        on=st+int(active[0]);off=st+int(active[-1])+1
        # Lower the bed slowly around sentences. Pull back on ducking for exposed passages.
        amount=1.
        if t<32 or 80<t<96 or 128<t<160 or t>208:amount=.44
        if j==13:amount=.68
        if j>=32:amount=.70
        release={28:.30,25:.25,19:.68}.get(j,.92)
        addshape(duck,on,off,.49 if j!=29 else .22,release,amount)
        # Do not pull the music up and down on each intake of breath.
        if prev:
            last,level=prev
            gap=(on-last)/R
            if gap<1.5:
                blend=np.clip((1.5-gap)/.70,0.,1.)
                floor=min(amount,level)*(.24+.61*blend)
                duck[last:on]=np.maximum(duck[last:on],floor)
        prev=(off,amount)
        subs.append(f'{j+1}\n{stamp(on/R-.04)} --> {stamp(off/R+.085)}\n{words}\n')
        placement.append(dict(number=j+1,take=key,inpoint=a,outpoint=z,start=round(on/R,4),end=round(off/R,4),dry_lufs=round(float(lu(x)+3.01),2),gain_db=round(float(gain),2),text=words.replace('\n',' ')))
    duck=ndimage.uniform_filter1d(duck,n(.117))
    # Preserve space for the two-beat and four-beat rests as well as the full bass entrances.
    for j in [i for i,v in enumerate(SHOTS) if v[1] in ('departure','saturn','crescent','flip','wind','harp','carrier')]:
        idx=n(b[j])
        print('transition',j,round(b[j],3),'attenuation dB',round(float(duck[idx]*4.1),3))
    music=song*g(-1.83)
    side=(music[:,0]-music[:,1])*.5
    mid=music.mean(1)
    focus=signal.sosfiltfilt(signal.butter(2,[370,4400],'bandpass',fs=R,output='sos'),mid).astype('f')
    mid-=(1.-g(-2.47*duck))*focus
    backing=np.stack((mid+side,mid-side),1)*g(-4.1*duck[:,None])
    stereo=stereo_tails(voice)
    effects=np.zeros_like(song)
    # Voyager 1 plasma wave observations. Ease the bright whistle in behind the heliopause.
    s=decode(base/'assets/PIA17045.mp4').mean(1)[n(40.60):n(46.67)]
    s=finish_edges(second_order(s,'bandpass',[460,5200]),1010)
    s*=g(-41.-lu(s)-3.)
    st=n(conform(177.74,c))
    effects[st:st+len(s),0]+=s*.88
    effects[st:st+len(s),1]+=np.roll(s,19)
    combined=backing+stereo+effects
    y,red,frac=peaklimit(combined)
    info=dict(duration=len(y)/R,rate=R,samples=len(y),tempo=c['bpm'],source_sha256=c['sha256'],voice_cues=placement,maximum_reduction_db=red,limiter_active_fraction=frac)
    for name,data in [('Film',y),('Music',song*g(-3.55)),('Voices',stereo),('Backing',backing),('Observations',effects)]:
        # Floating point buses re-sum exactly before limiting, including isolated transients above 0 dBFS.
        play=name in ('Film','Music')
        assert np.isfinite(data).all() and (not play or abs(data).max()<1.)
        sf.write(dest/(name+'.wav'),data,R,subtype='PCM_24' if play else 'FLOAT')
        print(name,'peak',round(float(db(abs(data).max())),3),'LUFS',round(float(lu(data)),2),flush=True)
    info['greeting']=placement[-1]['start']
    print('max reduction',round(red,3),'fraction attenuated',round(frac,5))
    (dest/'cues.json').write_text(json.dumps(info,indent=2))
    (dest/'Voyager.en.srt').write_text('\n'.join(subs))
    for path,txt in [(root/'data/script.json',json.dumps([v['text'] for v in placement],indent=2)),(root/'data/Narration.txt',script()+'\n')]:
        if not path.exists():path.write_text(txt)
        assert path.read_text()==txt, 'Existing words changed.'
if __name__=='__main__':make(sys.argv[1])
