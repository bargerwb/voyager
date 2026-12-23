"""Audit the actual exposure commands before retiring transient input buffers.
This measures event delivery and shot boundaries, not perceived response time."""
from film import *
from performance import bank
import re

def audit(version):
    assert re.fullmatch(r'(prism|signal)[A-Za-z0-9]+',version)
    data=[]
    for n in range(9):
        src=W/f'{version}_{n:02d}.bin'
        assert src.is_file() and not src.is_symlink()
        data.append(np.fromfile(src,'<f4').reshape(-1,56,4))
    x=np.concatenate(data)
    t=x[:,0,2].astype(float)
    frames=np.rint(t*float(FPS)).astype(int)
    c=configuration()
    beats=bank()
    assert np.all(np.diff(t)>=0)
    assert np.array_equal(np.unique(frames),np.arange(framecount(c)))
    assert np.all(x[:,0,:2]==[3840,2160])
    assert np.all(np.bincount(frames)[frames]==x[:,7,3])
    assert np.all(x[:,55,1]==(2 if version.startswith('signal') else 1))
    cut_frames=np.rint(np.array(boundaries(c)[:-1])*float(FPS)).astype(int)
    shots=np.searchsorted(cut_frames,frames,side='right')-1
    assert np.array_equal(x[:,55,0],shots)
    assert np.all(x[shots==cut_index('earth'),35:37]==0) or (
        version.startswith('prism') and np.all(x[shots==cut_index('earth'),35]==0)
        and np.all(x[shots==cut_index('earth'),36,0]==0))
    report=dict(frames=framecount(c),exposures=len(x),shots=len(cut_frames),recording=c['sha256'],
                stage='first active shutter sample, before effect attack and decay',events={})
    for name,slot in [('low',42),('back',44),('top',45),('note',46)]:
        events=beats[name]
        # The aperture samples the recording with a tolerance of one audio sample.
        k=np.searchsorted(t,events[:,0]-.000020)
        assert np.allclose(x[k,slot,1:],events[:,1:],atol=.000001)
        dt=t[k]-events[:,0]
        assert np.allclose(x[k,slot,0],np.maximum(dt,0.),atol=1.e-6)
        assert max(abs(dt))<1/float(FPS)
        report['events'][name]=dict(count=len(k),median_ms=round(float(np.median(dt))*1000.,4),
            max_abs_ms=round(float(np.max(np.abs(dt)))*1000.,4))
    harp=np.array(json.loads((root/'data/harp.json').read_text()))
    onset=beats['note'][:,0]
    assert np.all(np.min(np.abs(harp[:,0,None]-onset[None,:]),axis=1)<1./48000.)
    report['harp_notes_matched']=len(harp)
    report['control_hash']=hashlib.sha256(x[:,40:55,:].tobytes()).hexdigest()
    if version.startswith('signal'):
        ref=json.loads((root/'data/proof/prismD-score.json').read_text())
        assert report['control_hash']==ref['control_hash']
    dest=root/'data/proof'/(version+'-score.json')
    if not dest.exists():
        with dest.open('x') as f:json.dump(report,f,indent=2)
    assert json.loads(dest.read_text())==report
    print(report)
if __name__=='__main__':audit(sys.argv[1])
