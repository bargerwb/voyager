"""Package verified renders. Keep the presentation names out of the staging directory."""
from film import *
import argparse, re
from pathlib import Path
import struct
import soundfile as sf
from fractions import Fraction
PROOF=root/'data/proof'
def checked(run):
    print('Starting',run[-1].name if isinstance(run[-1],Path) else run[-1],flush=True)
    sp.run(['ffmpeg','-nostdin','-hide_banner','-v','warning','-xerror','-n',*run],check=True)
def audio(version,which):
    assert re.fullmatch('[a-zA-Z0-9]+',version)
    p=E/version/(which+'.m4a')
    if not p.is_file():
        checked(['-i',p.with_suffix('.wav'),'-map_metadata','-1','-c:a','aac_at','-ar','48000','-b:a','320k',
                  '-movie_timescale','240000','-metadata','title=Voyager','-movflags','+faststart',p])
    q=json.loads(sp.check_output(['ffprobe','-v','error','-show_streams','-of','json',p]))['streams'][0]
    assert (q['codec_name'],int(q['sample_rate']),q['channels'],int(q['start_pts']))==('aac',48000,2,0)
    assert abs(int(q['duration_ts'])-sf.info(p.with_suffix('.wav')).frames)<1024
    return p
def decoder_caps(src):
    # Read only the small moov atom. This is specifically the M4 Main10 encoder layout.
    with src.open('rb') as f:
        while True:
            size,kind=struct.unpack('>I4s',f.read(8)); header=8
            if size==1:size,=struct.unpack('>Q',f.read(8));header=16
            assert size>=header
            if kind==b'moov':
                assert size<=4*1024*1024
                base=f.tell()
                moov=f.read(size-header)
                assert moov.count(b'hvcC')==1 and b'hvc1' in moov
                j=moov.index(b'hvcC')
                size,=struct.unpack_from('>I',moov,j-4)
                return base+j+4,moov[j+4:j+size-4]
            f.seek(size-header,1)
def normalized_caps(raw):
    # hevc_videotoolbox assigns Main-tier 5.2 and 6.1 across the reel, based on
    # requested bitrate. For the complete reel signal 5.1 High tier (4K60),
    # after validating picture dimensions and rate/buffer limits. All three
    # levels must agree. Do not proceed for any unrecognized configuration.
    data=bytearray(raw)
    assert len(data)==110 and data[0]==1 and data[22]==3
    assert data[23:30]==bytes.fromhex('a0000100184001')
    assert data[52:59]==bytes.fromhex('a1000100294201')
    assert data[98:105]==bytes.fromhex('a2000100074401')
    assert data[1]==data[34]==data[60] and data[1] in (2,34)
    assert data[12]==data[48]==data[74] and data[12] in (153,156,180,183,186)
    # In profile_tier_level the two high bits are profile_space and
    # the third bit is general_tier_flag. Keep both profile_space bits clear.
    for k in [1,34,60]:data[k]=0x22
    # Match Rec.709 VUI in the encoder-specific header and the MP4 colr tag.
    assert data[94]==data[95] and data[94] in (2,4) and data[96]==2
    data[94]=data[95]=2
    for k in [12,48,74]:data[k]=153
    return bytes(data)
def packet_metrics(src,count,hd=False):
    cmd=['ffprobe','-v','error','-select_streams','v:0','-show_entries','packet=pts,dts,duration,size,flags','-of','csv=p=0',src]
    packets=[x.split(',') for x in sp.check_output(cmd,text=True).strip().splitlines() if x.strip()]
    a=np.array([[int(i) for i in r[:4]] for r in packets],np.int64)
    assert len(a)==count and np.array_equal(np.sort(a[:,0]),1001*np.arange(count)) and np.all(a[:,2]==1001)
    assert np.all(np.diff(a[:,1])==1001)
    assert packets[0][4].startswith('K')
    if not hd:assert np.all(a[:,0]==a[:,1])
    fps=30000/1001 if hd else 60000/1001
    peak=max(np.convolve(a[:,3]*8,np.ones(round(fps)),mode='valid'))/1.e6
    rate=50000000. if hd else 160000000.
    buffer=np.cumsum(a[:,3]*8-rate/fps)
    occ=max(buffer-np.minimum.accumulate(np.minimum(buffer,0)))
    assert max(a[:,3])*8<rate and occ<rate and peak<rate/1.e6
    return dict(frame_count=len(a),first_pts=int(a[0,0]),last_pts=int(a[-1,0]),fps=fps,
                all_frame_times_contiguous=True,peak_one_second_Mbps=round(float(peak),3),
                max_excess_buffer_Mbit=round(float(occ)/1.e6,3),key_frames=sum(x[4].startswith('K') for x in packets))
def check_sources(version):
    assert re.fullmatch('[a-zA-Z0-9]+',version)
    c,b,k=timeline()
    plan=cache/(version+'.txt')
    srcs=[cache/p for p in re.findall("file '([a-zA-Z0-9_]+\\.mov)'",plan.read_text())]
    assert len(srcs)==9 and plan.read_text()==''.join("file '"+p.name+"'\n" for p in srcs)
    first=None
    span=0
    for p in srcs:
        meta=json.loads(p.with_suffix('.json').read_text())
        assert meta['first']==span and p.stat().st_size==meta['bytes']
        span+=meta['frames'];assert meta['last']+1==span
        assert p.is_file() and not p.is_symlink()
        norm=normalized_caps(decoder_caps(p)[1])
        if first is None:first=norm
        assert first==norm
        v=probe(p)
        assert v['width']*v['height']==8294400 and v['pix_fmt']=='yuv420p10le' and v['has_b_frames']==0
        assert float(Fraction(v['avg_frame_rate']))*v['width']*v['height']<534773760
    assert span==framecount(c)
    return plan,first
def flags(version,mus=False,hd=False):
    title='Voyager'+(' — Psychedelic' if version.lower().startswith('prism') else ' — Signal' if version.lower().startswith('signal') else '')+(' — Music Only' if mus else '')
    return ['-map_metadata','-1','-map_chapters','-1','-metadata','title='+title,
            '-metadata:s:a:0','language='+('zxx' if mus else 'eng'),
            '-metadata:s:a:0','handler_name='+('Music only' if mus else 'Narration and music'),
            '-metadata:s:v:0','handler_name=Voyager in '+('HD' if hd else '4K'),'-metadata','comment=Voyager',
            '-video_track_timescale',('30000' if hd else '60000'),'-movie_timescale','240000','-moov_size','1048576']
def uhd(version,mix,music=False):
    plan,caps=check_sources(version)
    title='Music' if music else 'Film'
    a=audio(mix,title)
    out=E/(version+'-'+mix+'-'+title+'-4K.mp4')
    assert not out.exists()
    # Set integer time stamps explicitly. MOV stores rounded edit durations
    # and a concat default would carry those rounding errors into later shots.
    checked(['-f','concat','-safe','0','-i',plan,'-i',a,'-map','0:v:0','-map','1:a:0','-c','copy',
             '-bsf:v','setts=ts=N*1001:duration=1001:time_base=1/60000','-tag:v','hvc1','-color_primaries','bt709','-color_trc','bt709','-colorspace','bt709',
             '-color_range','tv','-movflags','+write_colr',*flags(version,music),out])
    m=packet_metrics(out,framecount(configuration()))
    print(m,flush=True)
    pos,before=decoder_caps(out)
    assert out.parent.resolve()==(mount()/'Edit').resolve() and not out.is_symlink()
    assert normalized_caps(before)==caps
    with out.open('r+b') as f:
        f.seek(pos);assert f.read(len(caps))==before
        f.seek(pos);assert f.write(caps)==len(caps)
        f.flush();os.fsync(f.fileno())
    assert decoder_caps(out)[1]==caps
    hdr=probe(out)
    assert hdr['level']==153 and hdr.get('color_primaries')==hdr.get('color_transfer')==hdr.get('color_space')=='bt709'
    trace=sp.run(['ffmpeg','-nostdin','-loglevel','info','-xerror','-i',out,'-c:v','copy','-frames:v','1',
                  '-an','-bsf:v','trace_headers','-f','null','-'],check=True,capture_output=True,text=True).stderr
    for tag,expected in [('general_tier_flag',1),('general_level_idc',153),('colour_primaries',1),('transfer_characteristics',1),('matrix_coefficients',1)]:
        rows=[r for r in trace.splitlines() if tag in r]
        assert rows and all(row.strip().endswith('= '+str(expected)) for row in rows), (tag,rows)
    (PROOF/(out.stem+'.cadence.json')).write_text(json.dumps(m,indent=2))
    print('Ready for playback check',out.name,flush=True)
    return out
def downsample(version,mix):
    plan,caps=check_sources(version)
    src=E/(version+'-'+mix+'-Film-4K.mp4')
    assert src.exists() and decoder_caps(src)[1]==caps
    out=E/(version+'-'+mix+'-Film-HD.mp4')
    assert not out.exists()
    # Use each even frame and the same encoded stereo stream. Scale in Rec.709
    # with accurate rounding, filtering and dithering to 8 bits.
    vf="select='not(mod(n,2))',setpts=N*1001/(30000*TB),scale=1920:1080:flags=lanczos+accurate_rnd+full_chroma_int:in_color_matrix=bt709:out_color_matrix=bt709:in_range=tv:out_range=tv:sws_dither=ed,format=yuv420p"
    checked(['-hwaccel','videotoolbox','-i',src,'-map','0:v:0','-map','0:a:0','-c:a','copy','-vf',vf,
             '-r','30000/1001','-fps_mode','cfr','-c:v','libx264','-threads','6','-preset','medium','-crf','15',
             '-profile:v','high','-level:v','4.1','-maxrate','23M','-bufsize','27M','-g','60','-tag:v','avc1',
             '-color_primaries','bt709','-color_trc','bt709','-colorspace','bt709','-color_range','tv',*flags(version,hd=True),out])
    m=packet_metrics(out,math.ceil(framecount(configuration())/2),True)
    (PROOF/(out.stem+'.cadence.json')).write_text(json.dumps(m,indent=2))
    print('Ready for playback check',out.name,m,flush=True)
    return out
if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('version')
    args.add_argument('mix')
    args.add_argument('output',choices=['film','hd','music'])
    req=args.parse_args()
    mount()
    if req.output=='hd':downsample(req.version,req.mix)
    else:uhd(req.version,req.mix,req.output=='music')
