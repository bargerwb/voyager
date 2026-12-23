"""Sun-centered ecliptic vectors in AU. One request at a time per JPL policy."""
from urllib.parse import urlencode
import subprocess, json, numpy as np, datetime as dt
from attach import root
A=root/'inputs/assets'
def vectors(ident,start,stop,step='10d',center='500@10'):
    args=dict(COMMAND=str(ident),CENTER=center,EPHEM_TYPE='VECTORS',START_TIME=start,STOP_TIME=stop,STEP_SIZE=step,VEC_TABLE='1',VEC_CORR='NONE',REF_PLANE='ECLIPTIC',OUT_UNITS='AU-D',CSV_FORMAT='YES',OBJ_DATA='NO')
    url="https://ssd.jpl.nasa.gov/api/horizons.api?format=json&"+urlencode({k:"'"+v+"'" for k,v in args.items()})
    data=json.loads(subprocess.check_output(['curl','--max-time','55','--retry','2','-sfL',url]))
    s=data.get('result','')
    if '$$SOE' not in s:raise ValueError(data.get('error',s[:500]))
    print([l for l in s.splitlines() if 'body name:' in l],flush=True)
    x=np.array([[float(v[i]) for i in [0,2,3,4]] for v in [row.split(',') for row in s.split('$$SOE')[1].split('$$EOE')[0].strip().splitlines()]])
    print(ident,x.shape,x[0],x[-1],flush=True)
    return x,url
def get(key,*args):
    dst=A/(key+'.npz')
    if dst.exists():return
    pos,url=vectors(*args)
    np.savez_compressed(dst,pos=pos,url=url)
if __name__=='__main__':
    for key,i,start in [('one',-31,'1977-09-06'),('two',-32,'1977-08-21'),('earth',399,'1977-08-21'),('jupiter',5,'1977-08-21'),('saturn',6,'1977-08-21'),('uranus',7,'1977-08-21'),('neptune',8,'1977-08-21')]:
        get(key,i,start,'2026-12-22' if i<0 else '1991-01-01','5d')
    get('flyby',-31,'1979-02-28','1979-03-11','30m','500@599')
    get('fork1',-31,'1980-11-09','1980-11-17','30m','500@699')
    get('fork2',-32,'1981-08-22','1981-08-30','30m','500@699')
