"""Build a loadable subtitle file independently of the pictures."""
from film import *
from dialogue import CUES,stamp
from pathlib import Path
import sys
def write_once(path,content):
    x=content.encode('utf-8')
    if not path.exists():
        with path.open('xb') as f:f.write(x)
    assert path.read_bytes()==x
def captions(mix):
    dst=mount()/'Extras'; dst.mkdir(exist_ok=True)
    c=configuration()
    rows=json.loads((E/mix/'cues.json').read_text())['voice_cues']
    # Split the longest phrases at spoken boundaries. Times are in take seconds.
    splits={1:[('if',3.34)],10:[('that',3.46)],
        13:[('Voyager',2.10),('Enough',4.44)],
        14:[('an',2.61),('spotted',4.62)]}
    break_before={1:['how fast'],2:["of Voyager's"],7:['Voyager 2'],8:['on a faster'],10:['were about','just once'],
                  13:['a little'],14:['Linda Morabito'],17:['soaring'],22:['back toward'],23:['in the streak'],
                  27:['of the bubble'],30:['until tomorrow'],32:['in fifty-five'],34:['who lived']}
    segments=[]
    for n,(r,cue) in enumerate(zip(rows,CUES),1):
        text=r['text']
        targets=[0]+[text.index(' '+s+' ')+1 for s,t in splits.get(n,[])]+[len(text)]
        loc=[r['start']-.055]+[conform(cue[3],c)+t for s,t in splits.get(n,[])]
        for j,(a,z) in enumerate(zip(targets,targets[1:])):
            line=text[a:z].strip()
            if len(line)>41:
                for term in break_before.get(n,[]):
                    if ' '+term in line:line=line.replace(' '+term,'\n'+term,1);break
            if len(line)>41 and '\n' not in line:line=cue[-1]
            assert max(map(len,line.splitlines()))<=42 and line.count('\n')<=1,(n,line)
            end=loc[j+1]-.058 if j<len(loc)-1 else r['end']+.28
            segments.append((loc[j],end,line))
    entries=[];rates=[]
    for i,(start,end,line) in enumerate(segments):
        stop=segments[i+1][0]-.065 if i+1<len(segments) else c['duration']-1.
        end=min(max(start+1.08,end,start+min(len(line)/17.,end-start+.255)),stop)
        assert end>start+.75 and end<=stop
        entries.append(f'{i+1}\n{stamp(start)} --> {stamp(end)}\n{line}\n')
        rates.append(len(line)/(end-start))
    assert ' '.join(' '.join(i[2].split()) for i in segments)==' '.join(r['text'] for r in rows)
    print('Subtitles',len(entries),'peak characters per second',round(max(rates),1))
    write_once(dst/'Voyager.en.srt','\n'.join(entries))
    write_once(dst/'Narration.txt',(root/'data/Narration.txt').read_text())
if __name__=='__main__':captions(sys.argv[1])
