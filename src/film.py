"""Frame-accurate, resumable 4K production. Keep intermediate streams in the output directory."""
from edit import *
from attach import mount,root
from pathlib import Path
import subprocess as sp
from fractions import Fraction
import os,sys,hashlib,time
FPS=Fraction(60000,1001)
cache=E/'shots'
def framecount(c):return math.ceil(c['duration']*float(FPS))
def digest(src):
    d=hashlib.sha256()
    with open(src,'rb') as f:
        for b in iter(lambda:f.read(1<<20),b''):d.update(b)
    return d.hexdigest()
def probe(src):
    x=json.loads(sp.check_output(['ffprobe','-v','error','-show_format','-show_streams','-of','json',src]))
    return next(s for s in x['streams'] if s['codec_type']=='video')
def make_frames(c,nums,w,h):
    mic=np.load(root/'data/impulses.npy')
    b=boundaries(c)
    state=[]
    harp=np.array(json.loads((root/'data/harp.json').read_text()))
    for num in nums:
        t=num/float(FPS)
        i,u,d=get_shot(t+1.e-7,c)
        energy=float(mic[min(len(mic)-1,round(t*48))])
        f=main_frame(i,u,d,t,w,h,energy)
        if SHOTS[i][1] in ('harp','flip'):
            k=bisect.bisect_right(harp[:,0],t+1.e-7)-1
            if k>=0:
                phase=t-harp[k,0]
                val=np.clip((np.log2(harp[k,1]/240.))*.40,.0,1.)
                f[25,3]=np.clip((harp[k,2]+36.)/14.,.11,1.1)*math.exp(-max(phase,0.)*10.)
                f[26,1]=1.13+val*1.68+.65*phase+(0.63 if SHOTS[i][1]=='harp' else .0)
        state.append(f)
    x=np.asarray(state,dtype='<f4')
    assert np.isfinite(x).all()
    return x
def shutter_data(c,nums,width=3840):
    # Stratified samples of a physical shutter. Never integrate across a cut.
    cuts=[round(t*float(FPS)) for t in boundaries(c)[:-1]]
    seq=[];counts=[]
    custom={
      'needle':(4,.29),'turntable':(7,.34),'engraving':(6,.31),'rotation':(7,.36),
      'vortex':(5,.42),'ice':(10,.47),'alignment':(4,.36),'saturn':(4,.4),
      'flip':(5,.37),'optics':(3,.39),'earth':(2,.33),'lens':(4,.37),
      'wind':(3,.40),'boundary':(3,.40),'dedication':(4,.36),'light':(4,.38),
      'outbound':(3,.34),'harp':(4,.33),'giant':(3,.38),'neptune':(4,.37)}
    for num in nums:
        i=bisect.bisect_right(cuts,num)-1
        count,span=custom.get(SHOTS[i][1],(3,.41))
        for sub in range(count):
            time=num+span*((sub+.5)/count-.5)
            seq.append(float(max(time,cuts[i])))
            counts.append(count)
    data=make_frames(c,seq,width,width*9//16)
    data[:,7,3]=counts
    return data
@functools.cache
def map_digest():
    listing=sorted(p for p in (E/'maps').iterdir() if not p.name.startswith('.'))
    return hashlib.sha256(''.join(p.name+digest(p) for p in listing).encode()).digest()
def stream(c,name,nums,width=3840,msaa=4,mb=68,full=False):
    h=width*9//16
    src=W/(name+'.bin')
    final=cache/(name+'.mov')
    target=cache/(name+'.part.mov')
    data=shutter_data(c,nums,width) if full else make_frames(c,nums,width,h)
    if name.lower().startswith('prism'):
        from prism import direct
        direct(data,c)
    if name.lower().startswith('signal'):
        from signal_cut import direct
        direct(data,c)
    sig=hashlib.sha256(map_digest()+data.tobytes()+(W/'filmE.metal').read_bytes()+(W/'renderE').read_bytes()+f'{msaa}:{mb}:max143'.encode()).hexdigest()
    metadata=cache/(name+'.json')
    if final.exists() and metadata.exists() and json.loads(metadata.read_text()).get('signature')==sig:
        x=probe(final)
        assert int(x['nb_frames'])==len(nums)
        print('verified cached',name,flush=True)
        return final
    if final.exists():raise RuntimeError(f'Old render of {name} exists. Use a fresh version or inspect it before cleanup.')
    assert not target.exists()
    data.tofile(src)
    raw=[str(W/'renderE'),str(E/'maps'),str(W/'filmE.metal'),str(src),str(msaa)]
    enc=['ffmpeg','-nostdin','-v','error','-n','-f','rawvideo','-pixel_format','p010le','-video_size',f'{width}x{h}','-framerate',str(FPS),'-i','pipe:0','-an','-c:v','hevc_videotoolbox','-profile:v','main10','-pix_fmt','p010le','-tag:v','hvc1','-b:v',f'{mb}M','-maxrate:v','143M','-bufsize:v','150M','-spatial_aq','1','-realtime','0','-g','120','-color_primaries','bt709','-color_trc','bt709','-colorspace','bt709','-color_range','tv','-video_track_timescale','60000',str(target)]
    begin=time.monotonic()
    with sp.Popen(raw,stdout=sp.PIPE) as r:
        with sp.Popen(enc,stdin=r.stdout) as e:
            r.stdout.close()
            status=e.wait()
        assert r.wait()==0 and status==0
    v=probe(target)
    assert (v['codec_name'],v['width'],v['height'],v['pix_fmt'],int(v['nb_frames']))==('hevc',width,h,'yuv420p10le',len(nums)),v
    assert Fraction(v['avg_frame_rate'])==FPS and v['codec_tag_string']=='hvc1'
    target.rename(final)
    meta=dict(signature=sig,exposures=len(data),frames=len(nums),seconds=len(nums)/float(FPS),fps=str(FPS),bytes=final.stat().st_size,elapsed=time.monotonic()-begin,first=int(nums[0]),last=int(nums[-1]))
    metadata.write_text(json.dumps(meta,indent=2))
    print(name,meta,flush=True)
    return final
def timeline():
    mount();cache.mkdir(exist_ok=True)
    c=configuration()
    assert digest(root/'inputs/track.webm')==c['sha256']
    b=boundaries(c)
    steps=[round(t*float(FPS)) for t in b[:-1]]+[framecount(c)]
    assert all(abs(i/float(FPS)-t)<.00001 for i,t in zip(steps,b[:-1]))
    return c,b,steps
def production(version,which=None):
    c,b,k=timeline()
    parts=[]
    reels=[cut_index(s) for s in ['needle','departure','giant','reverse','saturn','crescent','wind','harp','voice']]+[len(SHOTS)]
    for n,(i,j) in enumerate(zip(reels,reels[1:])):
        name=f'{version}_{n:02d}'
        if which!=None and n not in which:continue
        parts.append(stream(c,name,range(k[i],k[j]),mb=[58,76,80,86,74,64,85,77,70][n],full=True))
    if len(parts)==9:
        assert sum(int(probe(x)['nb_frames']) for x in parts)==framecount(c)
        (cache/(version+'.txt')).write_text(''.join("file '"+i.name+"'\n" for i in parts))
    print('complete',version,len(parts),flush=True)
if __name__=='__main__':
    os.chdir(Path(__file__).parent)
    c,b,k=timeline()
    if sys.argv[1]=='probe':
        frames=[v for n in [cut_index(s) for s in ['departure','io','saturn','flip','wind','harp','outbound']] for v in range(k[n]-60,k[n]+84)]
        stream(c,sys.argv[2],frames,width=3840,mb=78)
    elif sys.argv[1]=='film':
        production(sys.argv[2],list(map(int,sys.argv[3:])) or None)
    elif sys.argv[1]=='preview':
        stream(c,sys.argv[2],range(framecount(c)),width=1280,msaa=2,mb=13)
    else:raise ValueError(sys.argv[1])
