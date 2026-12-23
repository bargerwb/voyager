"""Drive the optics only from the uninterrupted stereo record, independent of the voice."""
import soundfile as sf
from scipy import signal,ndimage
import numpy as np
from score import color_runs
from film import E,root,mount,digest,configuration

def signals():
    mount()
    c=configuration()
    s,r=sf.read(E/'mix03/Music.wav',dtype='float32')
    assert r==48000 and len(s)==round(c['duration']*r)
    assert digest(root/'inputs/track.webm')==c['sha256']
    st=signal.resample_poly(s,1,2,axis=0)
    mid=st.mean(axis=1)
    side=.5*(st[:,0]-st[:,1])
    slow=color_runs(mid,24000,120,4096)
    fast=color_runs(mid,24000,120,1440)
    wide=color_runs(side,24000,120,1440)
    # Separate musical movement from simple gain changes. Suppress interframe
    # shimmer with continuous attack and release curves. Never use a flash timer.
    def contour(x,width,base=9,high=98.8):
        y=ndimage.gaussian_filter1d(np.sqrt(np.maximum(0.,x)),width/.005)
        lo,hi=np.percentile(y,[base,high])
        k=(y-lo)/(hi-lo)
        return np.clip(k,0.,1.)
    bass=contour(slow[:,:2].sum(axis=1),.034,9)
    treble=contour(fast[:,6:].sum(axis=1),.050,11)
    body=contour(.48*slow[:,2]+slow[:,3]+slow[:,4]+.67*slow[:,5],.082)
    stereo=contour(wide[:,2:].sum(axis=1),.146)
    drive=.43+.50*body+.42*stereo+.31*bass+.14*treble
    phase=np.cumsum(drive)*.005
    # Weave the measured harp line into the edge highlights. Give each note
    # its own trace that rings on above subsequent notes, including the rests.
    import json
    harp=np.array(json.loads((root/'data/harp.json').read_text()))
    sec=np.arange(len(bass))*.005
    note=np.zeros_like(bass)
    pitch=np.zeros_like(bass)
    for t,hz,db in harp:
        age=sec-t
        strength=(np.clip((db+36.)/16.,.08,1.)*np.exp(-np.maximum(age,0.)*5.9)
                *np.exp(-np.square(np.minimum(age,0.)/.045)))
        note+=strength
        pitch+=np.clip(np.log2(hz/225.)/2.4,0.,1.)*strength
    pitch=ndimage.gaussian_filter1d(pitch/np.maximum(.34,note),13)
    note=ndimage.gaussian_filter1d(np.clip(note,0,1),5)
    sig=np.column_stack([sec,bass,treble,body,stereo,phase,note,pitch])
    assert np.isfinite(sig).all()
    return sig
if __name__=='__main__':
    result=signals()
    for k in (0,32,56,72,80,96,128,136,144,160,176,190,192,208,216,224):
        v=result[k*200:(k+3)*200]
        print(k,'mean levels',np.round(v.mean(axis=0)[[1,2,3,4,6,7]],2))
    with (root/'data/modulation.npy').open('xb') as f:np.save(f,result.astype('<f4'))
