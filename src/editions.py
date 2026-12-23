"""Prepare a comparison sheet from the narrated editions. Use delivery hashes recorded after moving each file.
Run 'proof', inspect the sheet, then 'extras'. Stage a local HD copy via 'local'."""
from projector import *
from extras import write_once
import shutil

def inventory():
    output=mount().resolve(strict=True)
    orders=['masterC','signalE','prismD']
    rows={}
    for model in orders:
        for part in ['Projection','HD']:
            key=model+'_'+part
            item=json.loads((PROOF/(key+'-delivered.json')).read_text())
            raw=json.loads((PROOF/(key+'.json')).read_text())
            expected=json.loads((PROOF/'masterC_Projection.json').read_text())
            assert item['proof']==key and item['sha256']==raw['sha256'] and item['bytes']==raw['bytes']
            assert raw['audio_checks']['sha256_decoded_audio']==expected['audio_checks']['sha256_decoded_audio']
            assert re.fullmatch(r'Voyager[-a-zA-Z0-9]+\.mp4',item['file'])
            path=output/'Film'/item['file']
            assert path.stat().st_size==raw['bytes'] and path.resolve(strict=True)==path
            rows[key]=(path,item)
    assert len(set(p for p,_ in rows.values()))==6
    return output,rows

SHEET='Three-editions.jpg'
def proof():
    output,rows=inventory()
    write_once(PROOF/'Film.sha256',''.join(f"{r['sha256']}  Film/{path.name}\n" for path,r in rows.values()))
    final=W/SHEET
    assert not final.exists()
    binary=W/'compare'
    if not binary.exists() or binary.stat().st_mtime<Path(__file__).with_name('native').joinpath('compare.mm').stat().st_mtime:
        sp.run(['xcrun','clang++','-O2','-std=c++17','-Wno-deprecated-declarations','-fobjc-arc','-framework','AppKit',
           '-framework','Foundation','-framework','AVFoundation','-framework','CoreMedia','-framework','CoreGraphics',
           Path(__file__).with_name('native').joinpath('compare.mm'),'-o',binary],check=True)
    movies=[rows[m+'_Projection'][0] for m in ['masterC','signalE','prismD']]
    out=sp.check_output([binary,*movies,final],text=True)
    assert out.count('frame=')==21
    print(out)
    write_once(PROOF/'Three-editions-frames.txt',out+'sha256 '+digest(final)+'\n')

def extras():
    output,rows=inventory()
    dst=output/'Extras'
    assert dst.resolve(strict=True)==dst
    proof=W/SHEET
    assert (PROOF/'Three-editions-frames.txt').read_text().endswith('sha256 '+digest(proof)+'\n')
    if not (dst/SHEET).exists():
        with (dst/SHEET).open('xb') as f:f.write(proof.read_bytes())
    assert digest(proof)==digest(dst/SHEET)
    write_once(dst/'Guide.md',(Path(__file__).resolve().parents[1]/'README.md').read_text())
    print('Screening guide and comparison verified')

def local():
    _,rows=inventory()
    path,item=rows['signalE_HD']
    folder=root/'delivery'
    assert folder.resolve(strict=True)==folder
    dst=folder/path.name
    assert not dst.is_symlink()
    if not dst.exists():
        assert shutil.disk_usage(folder).free>3*(1<<30)+item['bytes']
        with path.open('rb') as inp,dst.open('xb') as out:
            shutil.copyfileobj(inp,out,1024*1024)
            out.flush()
            os.fsync(out.fileno())
    assert digest(dst)==item['sha256']
    print('HD verified',dst.name,item['sha256'])
if __name__=='__main__':
    {'proof':proof,'extras':extras,'local':local}[sys.argv[1]]()
