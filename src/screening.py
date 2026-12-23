"""Place only verified new masters in Film. Never touch any earlier edit."""
from assess import *
def deliver(version,kind):
    assert re.fullmatch('[a-zA-Z0-9]+',version)
    output=mount().resolve(strict=True)
    assert not (output/'Film').is_symlink() and not (output/'Edit').is_symlink()
    label,track,suffix={'film':('Projection','Film-4K','4K'),'music':('Music','Music-4K','Music-Only-4K'),'hd':('HD','Film-HD','HD')}[kind]
    proof=version+'_'+label
    report=json.loads((PROOF/(proof+'.json')).read_text())
    native=json.loads((PROOF/(proof+'-Apple.json')).read_text())
    filename='Voyager'+('-Psychedelic' if version.lower().startswith('prism') else '-Signal' if version.lower().startswith('signal') else '')+'-'+suffix+'.mp4'
    src=output/'Edit'/(version+'-mix03-'+track+'.mp4')
    dst=output/'Film'/filename
    packet=json.loads((PROOF/(src.stem+'.cadence.json')).read_text())
    assert packet['all_frame_times_contiguous'] and native['native_player_compatible']
    assert report['picture_checks']['decoded_frames']==native['frames']==packet['frame_count']
    assert not report['picture_checks']['unexpected'] and not report['audio_checks']['maximum_lag_samples']
    if kind=='music':
        assert np.array_equal(np.load(W/(proof+'_metrics.npy')),np.load(W/(version+'_Projection_metrics.npy')))
    if kind=='hd' or version.lower().startswith(('prism','signal')):
        match='Music' if kind=='music' else 'Projection'
        reference=json.loads((PROOF/('masterC_'+match+'.json')).read_text())
        assert report['audio_checks']['sha256_decoded_audio']==reference['audio_checks']['sha256_decoded_audio']
    assert not src.is_symlink() and not dst.is_symlink()
    assert src.exists()!=dst.exists(),(src,dst)
    if src.exists():
        assert src.is_file() and src.stat().st_size==report['bytes']
        assert not dst.exists() and src.parent==output/'Edit' and dst.parent==output/'Film'
        src.rename(dst)
    assert dst.is_file() and digest(dst)==report['sha256']
    assert checkmeta(dst,kind=='hd')['video']==report['video']
    item=dict(file=filename,proof=proof,sha256=report['sha256'],bytes=report['bytes'])
    out=PROOF/(proof+'-delivered.json')
    if not out.exists():
        with out.open('x') as f:json.dump(item,f,indent=2)
    assert json.loads(out.read_text())==item
    print('Verified',dst,flush=True)
if __name__=='__main__':
    for kind in sys.argv[2:]:deliver(sys.argv[1],kind)
