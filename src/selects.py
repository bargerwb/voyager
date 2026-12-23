from edit import *
from review import draw
import sys
def selects(begin,end,progs,name,width=384,cols=3,res=1536,aa=2,measure=False,proof=False):
    c=configuration()
    b=boundaries(c)
    frames=[]
    for i in range(begin,end):
        for g in progs:
            dur=b[i+1]-b[i]
            frames.append(main_frame(i,g,dur,b[i]+dur*g,res,res*9//16,.21))
    draw(frames,name,width=width,cols=cols,aa=aa,measure=measure,proof=proof)
if __name__=='__main__':
    selects(int(sys.argv[1]),int(sys.argv[2]),list(map(float,sys.argv[4:])) or [.08,.50,.93],sys.argv[3],measure=True)
