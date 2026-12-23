"""Preserve pre-existing reels and verify the animated eruption relative to the map."""
from projector import *

def validate_pele(c,k):
    v=make_frames(c,range(k[cut_index('io')],k[cut_index('caldera')]),3840,2160)
    def unitrows(x):return x/np.linalg.norm(x,axis=1)[:,None]
    def inner(x,y):return np.einsum('ij,ij->i',x,y)
    axis=v[:,18,:3].astype('f8')
    r=unitrows(np.cross(axis,[0,0,-1]));front=np.cross(r,axis)
    n=unitrows(v[:,32,:3].astype('f8'))
    u=.5-np.arctan2(inner(n,r),inner(n,front))/np.pi*.5+v[:,18,3]
    a=.5-np.arcsin(inner(n,axis))/np.pi
    err=np.hypot((u-PELE[0])*11445,(a-PELE[1])*5723)
    loc=v[:,17,:3]+v[:,17,3:]*n
    clear=inner(n,unitrows(loc))
    xy=(loc[:,:2]/loc[:,2:]/v[:,2,3:])*1080
    report=dict(start_frame=k[cut_index('io')],end_frame=k[cut_index('caldera')]-1,tested=len(v),
        max_surface_offset_texels=float(err.max()),max_look_cosine=float(clear.max()),
        height_in_globe_diameters=float(v[0,32,3]/2),max_displacement_pixels_per_shot=[np.ptp(arr,axis=0).round(2).tolist() for arr in (xy[:240],xy[240:])])
    print(report)
    assert clear.max()<0 and err.max()<.01
    assert all(v[0,32,3]==v[:,32,3]) and np.max(v[:,32,3])<.17
    assert np.ptp(xy[:240,0])>300 and np.ptp(xy[240:,0])>300
    return report

def join(name,versions):
    assert len(versions)==9
    assert all(re.fullmatch('[a-zA-Z0-9]+',s) for s in [name]+versions)
    sources=[cache/f'{v}_{i:02d}.mov' for i,v in enumerate(versions)]
    assert all(p.is_file() and not p.is_symlink() for p in sources)
    listing=''.join("file '"+p.name+"'\n" for p in sources)
    dest=cache/(name+'.txt')
    if not dest.exists():
        with dest.open('x') as f:f.write(listing)
    assert not dest.is_symlink() and dest.read_text()==listing
    check_sources(name)

if __name__=='__main__':
    c,b,k=timeline()
    report=validate_pele(c,k)
    out=PROOF/'Pele-registration.json'
    if not out.exists():out.write_text(json.dumps(report,indent=2))
    assert json.loads(out.read_text())==report
    join('masterC',['masterC' if i in (2,3) else 'masterB' for i in range(9)])
    print('Projection reels verified.')
