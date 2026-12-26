# steps.py LOG [N]: where the time went while `fhc build -v2` built packages, from the [time] lines in its output, and the N longest steps
import sys,collections
n=int(sys.argv[2]) if len(sys.argv)>2 else 15
rows=[]
for l in open(sys.argv[1]):
    if l.startswith('[time] '):
        f=l.split(None,4)
        if len(f)==5 and f[1].isdigit(): rows.append((int(f[1]),int(f[2]),int(f[3]),f[4].strip()))
end=max(a+b for _,a,b,_ in rows); hands=1+max(r[0] for r in rows)
kinds=collections.defaultdict(lambda:[0,0])
for h,a,b,w in rows: k=w.split()[0]; kinds[k][0]+=1; kinds[k][1]+=b
print(f'{end/1e6:.2f} s, {hands} hands, busy {sum(r[2] for r in rows)/end/hands*100:.0f}%')
for k,(c,t) in sorted(kinds.items(),key=lambda x:-x[1][1]): print(f'  {k:10} {c:5} {t/1e6:8.2f} s, {t/c/1000:.1f} ms each')
step=end/20
print('busy hands by twentieth:',' '.join('%.1f'%(sum(max(0,min(a+b,(i+1)*step)-max(a,i*step)) for _,a,b,_ in rows)/step) for i in range(20)))
print('longest:')
for h,a,b,w in sorted(rows,key=lambda r:-r[2])[:n]: print(f'  {a/1e6:7.2f} {b/1e3:8.0f} ms  {w}')
