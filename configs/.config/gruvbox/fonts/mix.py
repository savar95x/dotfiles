# Makes a weight of Geist between two others. Geist-Book.otf is half regular, half medium:
# mix.py Geist-Regular.otf Geist-Medium.otf 0.5 Book 450 Geist-Book.otf
# Geist is under the SIL Open Font License, see OFL.txt
import sys
from fontTools.ttLib import TTFont
from fontTools.cffLib.transforms import desubroutinize
from fontTools.cffLib.specializer import programToCommands, generalizeCommands, commandsToProgram
from fontTools.pens.boundsPen import BoundsPen
a,m=TTFont(sys.argv[1]),TTFont(sys.argv[2]); t=float(sys.argv[3]); name=sys.argv[4]; weight=int(sys.argv[5])
mix=lambda x,y:round(x+(y-x)*t)
for f in(a,m): desubroutinize(f['CFF '].cff)
ta,tm=a['CFF '].cff.topDictIndex[0],m['CFF '].cff.topDictIndex[0]
pa,pm=ta.Private,tm.Private
# hints say which edges sit on whole pixels. Where both weights have the same they are mixed too, else regular's are used
STEMS={'hstem','hstemhm','vstem','vstemhm'}
def parts(cs):
    cs.decompile(); head=[]; path=[]; masks={}
    for op,args in generalizeCommands(programToCommands(cs.program)):
        if op=='' and not path and not head: continue # the width
        if op=='' and isinstance(args[0],bytes): masks[len(path)].append((op,args))
        elif op in STEMS or (op=='' and not path): head.append((op,args))
        elif op in('hintmask','cntrmask'): masks.setdefault(len(path),[]).append((op,args))
        elif op=='endchar': pass
        else: path.append((op,args))
    return head,path,masks
same=lambda x,y:[(o,len(v)) for o,v in x]==[(o,len(v)) for o,v in y]
both=lambda x,y:[(o,[mix(i,j) for i,j in zip(u,v)]) for (o,u),(_,v) in zip(x,y)]
bad=[]; hints=[]
for n in a.getGlyphOrder():
    ca,cm=ta.CharStrings[n],tm.CharStrings[n]
    ha,xa,ka=parts(ca); hm,xm,_=parts(cm)
    wa,wm=a['hmtx'][n],m['hmtx'][n]
    if not same(xa,xm): bad.append(n); continue
    if same(ha,hm): head=both(ha,hm)
    else: head=ha; hints.append(n)
    x=both(xa,xm); out=[]
    for i in range(len(x)+1): out+=ka.get(i,[])+x[i:i+1]
    w=mix(wa[0],wm[0])
    ca.program=[w-pa.nominalWidthX]+commandsToProgram(head+out)+['endchar']; ca.bytecode=None
    a['hmtx'][n]=(w,mix(wa[1],wm[1]))
print('hints of regular:',len(hints),hints[:12])
for k in('BlueValues','OtherBlues','FamilyBlues','FamilyOtherBlues','StemSnapH','StemSnapV'):
    u,v=getattr(pa,k,None),getattr(pm,k,None)
    if u and v and len(u)==len(v): setattr(pa,k,[mix(i,j) for i,j in zip(u,v)])
for k in('StdHW','StdVW'): setattr(pa,k,mix(getattr(pa,k),getattr(pm,k)))
print('kept from regular:',len(bad),bad[:60])
print('nominal/default width',pa.nominalWidthX,pm.nominalWidthX,pa.defaultWidthX,pm.defaultWidthX)
a['OS/2'].usWeightClass=weight
N=a['name']; ps='Geist-'+name
for i,v in((1,'Geist '+name),(2,'Regular'),(3,ps),(4,'Geist '+name),(6,ps),(16,'Geist'),(17,name)): N.setName(v,i,3,1,0x409)
c=a['CFF '].cff; c.fontNames=[ps]; ta.FullName='Geist '+name; ta.FamilyName='Geist'; ta.Weight=name
a.save(sys.argv[6])
f=TTFont(sys.argv[6]); g=f.getGlyphSet()
for ch in 'HxI': 
    p=BoundsPen(g); g[f.getBestCmap()[ord(ch)]].draw(p); print(ch,p.bounds,g[f.getBestCmap()[ord(ch)]].width)
