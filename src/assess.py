"""Read the distribution streams, check every video frame and compare audio phase
with the pre-encode 48 kHz master. The dramatic blackouts are intentionally short."""
from projector import *
from quality import movie
from itertools import groupby
from scipy import signal
import soundfile as sf
def ranges(mask):
    ans=[]
    for value,items in groupby(range(len(mask)),lambda j:bool(mask[j])):
        if value:
            a=list(items)
            ans.append([int(a[0]),int(a[-1])])
    return ans
def info(path):
    return json.loads(sp.check_output(['ffprobe','-v','error','-show_format','-show_streams','-of','json',path]))
def checkmeta(src,hd):
    c,b,k=timeline()
    obj=info(src)
    assert len(obj['streams'])==2
    v,a=obj['streams']
    assert float(obj['format']['start_time'])==0.
    assert (v['codec_type'],v['codec_tag_string'],v['width'],v['height'],v['pix_fmt'])==(
        ('video','avc1',1920,1080,'yuv420p') if hd else ('video','hvc1',3840,2160,'yuv420p10le'))
    assert (v['color_range'],v['color_space'],v['color_transfer'],v['color_primaries'])==('tv','bt709','bt709','bt709')
    assert Fraction(v['avg_frame_rate'])==FPS/(2 if hd else 1)
    assert int(v['nb_frames'])==math.ceil(framecount(c)/(2 if hd else 1))
    assert int(v['level'])==(41 if hd else 153)
    assert v['start_pts']==a['start_pts']==0
    assert (a['codec_name'],int(a['sample_rate']),a['channels'])==('aac',48000,2)
    assert abs(int(a['duration_ts'])-round(c['duration']*48000))<1024
    assert abs(float(v['duration'])-float(a['duration']))<=1/float(FPS)
    assert float(v['bit_rate'])>1000000
    return dict(video={k:v[k] for k in ['codec_name','codec_tag_string','profile','level','pix_fmt','width','height','avg_frame_rate','color_space','color_range','duration','nb_frames','bit_rate']},
                audio={k:a[k] for k in ['codec_name','profile','sample_rate','channels','duration','bit_rate']},bytes=src.stat().st_size)
def checkaudio(path,master):
    # Inspect the actual soundtrack sample by sample with the edit list applied.
    y=sp.check_output(['ffmpeg','-nostdin','-loglevel','error','-xerror','-i',path,'-map','0:a:0','-f','f32le','-'])
    a=np.frombuffer(y,'<f4').reshape(-1,2)
    b,sr=sf.read(master,dtype='float32')
    assert np.isfinite(a).all() and abs(a).max()<1 and sr==48000
    assert 0<=len(a)-len(b)<2048,(len(a),len(b))
    # Check both channels before and after each edit, including the last notes.
    a=a[:len(b)]
    diffs=[]
    c,markers,frames=timeline()
    for t in markers[:-1]+[31.,96.,135.,159.,177.,190.,212.,220.,223.]:
        p=max(0,round((t-1.)*sr));q=p+2*sr
        for ch in (0,1):
            x=b[p:q,ch];z=a[p:q,ch]
            offset=int(signal.correlate(z,x,mode='full',method='fft').argmax())-len(x)+1
            corr=float(np.corrcoef(z,x)[0,1])
            diffs.append((t,ch,offset,corr))
    worst=min(diffs,key=lambda r:r[-1])
    off=max(abs(r[2]) for r in diffs)
    print('Analyzed',len(diffs),'timing checks. Maximum lag',off,'samples. Minimum correlation',worst,flush=True)
    assert off<=1 and worst[-1]>.977
    assert abs(a[-sr:]).max()<.0002
    r=sp.run(['ffmpeg','-hide_banner','-nostdin','-nostats','-loglevel','info','-xerror','-f','f32le','-ar','48000','-ac','2','-i','pipe:0',
              '-af','ebur128=peak=true:framelog=verbose','-f','null','-'],input=y,stderr=sp.PIPE,check=True)
    summary=r.stderr.decode().split('Summary:')[-1]
    def read(tag):
        return float(re.search(tag+r'\s*(-?[0-9.]+)',summary)[1])
    integrated=read('I:');peak=read('Peak:');span=read('LRA:')
    assert peak<=-.9 and -19.<integrated<-13.5,(peak,integrated,summary)
    report=dict(verified_reference_samples=len(b),sha256_decoded_audio=hashlib.sha256(y).hexdigest(),
       phase_checks=len(diffs),maximum_lag_samples=off,lowest_correlation=round(worst[-1],6),
       loudness_LUFS=integrated,true_peak_dBTP=peak,range_LU=span)
    print(report,flush=True)
    return report
def review(src,mix,label,hd,music):
    c,b,k=timeline()
    assert label.isidentifier()
    report=checkmeta(src,hd)
    assert src.is_file() and not src.is_symlink()
    print(src.name,report,flush=True)
    report['audio_checks']=checkaudio(src,E/mix/('Music.wav' if music else 'Film.wav'))
    (PROOF/(label+'-sound.json')).write_text(json.dumps(report,indent=2))
    scale=2 if hd else 1
    indices=[round((s+(e-s)*p)/scale) for s,e in zip(k,k[1:]) for p in [.09,.54,.92]]
    m=movie(src,label,indices,3,384)
    seq=np.arange(len(m))*scale
    dark=(m[:,4]<8)|(m[:,1]<.01)
    expected=(seq<16)|((seq>=k[cut_index('wind')]-45)&(seq<k[cut_index('wind')]))|(seq>=k[-1]-108)
    # The actual still develops one colour plane at a time through a
    # low-contrast toe. Motion at 320 pixels can fall below the detector.
    # Decode through that instant at native precision to distinguish the
    # onset of the exposure from a black frame or encoder freeze.
    opening=k[cut_index('earth')]
    onset=(seq>=opening)&(seq<opening+10)
    assert m[onset,4].min()>10 and m[onset,0].min()>2.
    step=math.ceil(opening/scale)
    count=math.ceil(10/scale)
    hashes=sp.check_output(['ffmpeg','-nostdin','-v','error','-xerror','-ss',f'{step*scale/float(FPS):.7f}',
       '-i',src,'-frames:v',str(count),'-map','0:v:0','-f','framehash','-hash','sha256','-'],text=True)
    native=[q.split(',')[-1].strip() for q in hashes.splitlines() if q and q[0]!='#']
    assert len(native)==count and len(set(native))==count,native
    report['first_photo_frames']=dict(first=step,count=count,unique_native_frames=len(set(native)),sha256=native)
    extra=ranges(dark&~(expected|onset))
    report['picture_checks']=dict(decoded_frames=len(m),dark_or_stationary_runs=ranges(dark),unexpected=extra,
              max_near_white_fraction=round(float(m[:,2].max()),6),mean_luma=round(float(m[:,0].mean()),3))
    print('Unexpected low motion',extra,'black spans',report['picture_checks']['dark_or_stationary_runs'],flush=True)
    assert not any(e-s>2 for s,e in extra) and m[:,2].max()<.025
    report['sha256']=digest(src)
    (PROOF/(label+'.json')).write_text(json.dumps(report,indent=2))
    print('Playback checks complete',label,report['sha256'],flush=True)
    return report
if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('folder',choices=['Edit','Film','Extras'])
    args.add_argument('file')
    args.add_argument('label')
    args.add_argument('--mix',default='mix03')
    args.add_argument('--hd',action='store_true')
    args.add_argument('--music',action='store_true')
    opt=args.parse_args()
    p=mount()/opt.folder/opt.file
    assert p.parent==(mount()/opt.folder) and p.suffix=='.mp4'
    review(p,opt.mix,opt.label,opt.hd,opt.music)
