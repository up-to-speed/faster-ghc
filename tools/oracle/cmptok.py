import sys,re,collections
W=open('/tmp/fghc-research-path').read().strip()+'/hslex/'
def ghc():
    d={}; cur=None
    for p in range(4):
        for l in open(W+f'ghc.{p}.txt',errors='replace'):
            if l.startswith('FILE '): cur=d.setdefault(l[5:].rstrip('\n'),[]); continue
            if l.startswith('LEXFAIL'): cur.append(('FAIL',0,'')); continue
            a,k=l.rstrip('\n').split(' ',1); s,e=a.split('-'); 
            if k in('ITvocurly','ITvccurly') or 'omment' in k or k.startswith('ITdoc') or (k=='ITsemi' and s==e): continue
            sl,sc=s.split(':'); cur.append((int(sl),int(sc),k))
    return d
def ours():
    d={}; cur=None
    for l in open(W+'ours.txt',errors='replace',newline='\n'):
        if l.startswith('FILE '): cur=d.setdefault(l[5:].rstrip('\n'),[]); continue
        if '\0' in l:
            pre,k=l.rstrip('\n').rsplit('\0',1); m=re.match(r'(\d+):(\d+) (.*)',pre,re.S)
            if m: cur.append((int(m[1]),int(m[2]),k.replace('Tok.',''),m[3]))
            else: cur.append(('?',0,k,pre))   # multi-line token text; position was on an earlier line
        elif l.startswith('ERROR'): cur.append(('ERR',0,l.strip(),''))
        else:
            m=re.match(r'(\d+):(\d+) (.*)',l)
            if m and not (cur and cur[-1][0]=='open'): cur.append(('open',int(m[1]),int(m[2]),''))
    # join multi-line tokens: an 'open' record followed by its closing '?' record
    for f,ts in d.items():
        out=[]; 
        for t in ts:
            if t[0]=='open': out.append(t); continue
            if t[0]=='?' and out and out[-1][0]=='open': o=out.pop(); out.append((o[1],o[2],t[2],'<multiline>')); continue
            out.append(t)
        d[f]=out
    return d
def strip_g(ts):
    out=[]; skip=False
    for t in ts:
        k=t[2]
        if k.endswith('_prag'):
            if k=='ITclose_prag': skip=False
            else: skip=True
            continue
        if not skip: out.append(t)
    return out
def strip_o(ts):
    out=[]; skip=False
    for t in ts:
        k=str(t[2])
        if k.startswith('Pragma'): skip = k!='PragmaClose'; continue
        if not skip: out.append(t)
    return out
g,o=ghc(),ours(); files=len(g); bad=0; tok=0; kinds=collections.defaultdict(collections.Counter); shown=0
for f,gt in g.items():
    if any(t[0]=='FAIL' for t in gt): print('GHC lexfail',f[-70:]); continue
    a=strip_g(gt); b=strip_o(o.get(f,[])); tok+=len(a)
    pa=[(x[0],x[1]) for x in a]; pb=[(x[0],x[1]) for x in b]
    if pa!=pb:
        bad+=1
        if shown<8:
            i=next((i for i,(x,y) in enumerate(zip(pa,pb)) if x!=y),min(len(pa),len(pb))); shown+=1
            print('DIFF',f[-75:],'\n   ghc ',a[max(0,i-1):i+3],'\n   ours',b[max(0,i-1):i+3])
        continue
    for x,y in zip(a,b): kinds[x[2]][y[2]]+=1
print(files,'files',tok,'tokens;',bad,'files differ in positions')
for k,c in sorted(kinds.items()):
    if len(c)>1 or '-v' in sys.argv: print(f'  {k}: {dict(c.most_common(6))}')
print('one-to-one:',sum(len(c)==1 for c in kinds.values()),'of',len(kinds),'GHC kinds')
