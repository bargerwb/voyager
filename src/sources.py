from pathlib import Path
import subprocess as sp, hashlib, concurrent.futures, json
from attach import root
D=root/'inputs/assets'
nasa='https://assets.science.nasa.gov/content/dam/science/'
svs=nasa+'cds/svs/a000000/a004800/a004851/'
sources={'Voyager.glb':nasa+'psd/solar/2023/09/v/Voyager.glb','sky.exr':svs+'starmap_2020_8k_gal.exr','cover.jpg':'https://science.nasa.gov/wp-content/uploads/2024/03/voyager-record-cover-446eb9.jpg','earth-photo.jpg':nasa+'psd/photojournal/pia/pia23/pia23645/PIA23645.jpg'}
sources['PIA23606.jpg']=nasa+'psd/photojournal/pia/pia23/pia23606/PIA23606.jpg'
sources['PIA00708.jpg']=nasa+'psd/photojournal/pia/pia00/pia00708/PIA00708.jpg'
sources['PIA17045.mp4']=nasa+'psd/photojournal/pia/pia17/pia17045/PIA17045_20130906-640.mp4'
sources['label.jpg']='https://science.nasa.gov/wp-content/uploads/2024/03/voyager-gold-record-front.jpg'
sources['Io_Galileo_SSI_Global_Mosaic_ClrMerge_1km.tif']='https://planetarymaps.usgs.gov/mosaic/Io_Galileo_SSI_Global_Mosaic_ClrMerge_1km.tif'
for n in ['00323','02287']:
    sources[f'PIA{n}.jpg']=nasa+f'psd/photojournal/pia/pia{n[:2]}/pia{n}/PIA{n}.jpg'
sources['triton.jpg']=nasa+'cds/3d/resources/image/neptune---triton/Neptune%20-%20Triton.jpg'
sources['io.jpg']=nasa+'cds/3d/resources/image/jupiter---io-(b)/Jupiter%20-%20Io%20(B).jpg'
sources['greeting.wav']='https://science.nasa.gov/wp-content/uploads/2024/04/sounds-of-mars-voyager-hello-earth.wav'
for name in ['8k_jupiter.jpg','8k_saturn.jpg','8k_saturn_ring_alpha.png','2k_uranus.jpg','2k_neptune.jpg','8k_earth_daymap.jpg','8k_earth_nightmap.jpg','8k_earth_clouds.jpg','8k_moon.jpg']:
    sources[name]='https://www.solarsystemscope.com/textures/download/'+name
def fetch(item):
    name,url=item
    dst=D/name
    if not dst.is_file():
        res=sp.run(['curl','--retry','2','--connect-timeout','12','--max-time','180','--fail','-sSL',url,'-o',str(dst)+'.part'])
        if res.returncode:return (name,'unavailable')
        data=Path(str(dst)+'.part')
        if data.read_bytes()[4:8]!=b'ftyp' and data.read_bytes()[:4] not in [b'II*\x00',b'MM\x00*',b'RIFF',b'glTF',b'v/1\x01',b'\x89PNG'] and data.read_bytes()[:2]!=b'\xff\xd8':return (name,'wrong magic')
        data.rename(dst)
    print(name,dst.stat().st_size,flush=True)
    return (name,dict(bytes=dst.stat().st_size,sha256=hashlib.sha256(dst.read_bytes()).hexdigest(),url=url))
if __name__=='__main__':
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        manifest=dict(pool.map(fetch,sources.items()))
    (D/'sources.json').write_text(json.dumps(manifest,indent=2))
    print([(n,b) for n,b in manifest.items() if type(b)==str])
