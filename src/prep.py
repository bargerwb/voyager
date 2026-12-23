"""Prepare linear HDR maps, indexed geometry and calibrated, unmodified mission images."""
import os, struct, json, io, math
from pathlib import Path
from attach import root, mount
os.environ["OPENCV_IO_ENABLE_OPENEXR"]="1"
import cv2 as cv
import numpy as np
from PIL import Image
A=root/'inputs/assets'
W=root/'cache'
T=root/'output/Edit/maps'
def save(name,v,hdr=False):
    h,w=v.shape[:2]
    assert v.shape[2]==4 and (v.dtype==np.uint8 or hdr)
    with (T/(name+'.tex')).open('wb') as f:
        f.write(struct.pack('<3I',w,h,int(hdr)))
        np.ascontiguousarray(v,dtype=np.float16 if hdr else np.uint8).tofile(f)
    print(name,w,h,flush=True)
def tex(file):
    return np.asarray(Image.open(A/file).convert('RGBA'))
def gltf():
    b=(A/'Voyager.glb').read_bytes()
    assert b[:4]==b'glTF'
    l,=struct.unpack_from('<I',b,12)
    j=json.loads(b[20:20+l])
    def view(i):
        v=j['bufferViews'][i]
        o=l+28+v.get('byteOffset',0)
        return memoryview(b)[o:o+v['byteLength']]
    def array(i):
        a=j['accessors'][i]
        count={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        dt=np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']])
        v=j['bufferViews'][a['bufferView']]
        return np.ndarray((a['count'],count),dtype=dt,buffer=view(a['bufferView']),offset=a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*count),dt.itemsize))
    triangles=[]
    for node in j['nodes']:
        assert not set(node).intersection(('matrix','scale','rotation'))
        if 'mesh' not in node:continue
        for prim in j['meshes'][node['mesh']]['primitives']:
            mat=prim['material']
            if mat==4:continue
            attrs=prim['attributes'];P=array(attrs['POSITION']).copy()
            P+=node.get('translation',[0,0,0])
            N=array(attrs['NORMAL']);U=array(attrs['TEXCOORD_0']);I=array(prim['indices']).flatten()
            buf=np.c_[P,np.full(len(P),mat),N,np.ones(len(P)),U,np.zeros((len(P),2))].astype('<f4')
            triangles.append(buf[I])
    tris=np.concatenate(triangles)
    assert len(tris)%3==0 and np.isfinite(tris).all()
    print(len(tris)//3,'triangles',tris[:,:3].min(0),tris[:,:3].max(0))
    tris.tofile(T/'probe.bin')
    for i in range(3):
        im=Image.open(io.BytesIO(view(j['images'][i]['bufferView'])))
        save(f'm{i}',np.array(im.convert('RGBA')))
    return tris
if __name__=='__main__':
    mount()
    gltf()
    for name,filename in dict(day='8k_earth_daymap.jpg',night='8k_earth_nightmap.jpg',cloud='8k_earth_clouds.jpg',luna='8k_moon.jpg',jove='8k_jupiter.jpg',sat='8k_saturn.jpg',ice='8k_saturn_ring_alpha.png',uranus='2k_uranus.jpg',neptune='2k_neptune.jpg',io='io.jpg',gold='cover.jpg',dot='earth-photo.jpg',label='label.jpg',storm='PIA23606.jpg',triton='triton.jpg').items():
        v=tex(filename)
        if name=='ice':v=cv.resize(v,(8192,8),interpolation=cv.INTER_AREA)
        save(name,v)
    x=cv.imread(str(A/'sky.exr'),-1)
    assert x is not None and x.dtype==np.float32
    save('sky',cv.cvtColor(x[:,:,:3],cv.COLOR_BGR2RGBA),True)
    # Seamless noise octaves for surface structure and light scattering.
    rng=np.random.default_rng(1977)
    a=np.zeros((2048,2048,4),np.float32)
    for k in range(4):
        g=np.fft.rfft2(rng.normal(size=a.shape[:2]))
        d=np.hypot(np.fft.fftfreq(a.shape[0])[:,None],np.fft.rfftfreq(a.shape[1])[None,:])
        q=np.fft.irfft2(g*(d*d+(0.0025,0.012,0.024,0.066)[k]**2)**(-.76))
        a[:,:,k]=(q-q.mean())/q.std()
    save('noise',np.clip(a*39+128,0,255).astype('u1'))
    print(T)
