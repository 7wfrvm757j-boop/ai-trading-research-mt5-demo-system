import sys,zipfile,glob,csv,io,datetime as dt
import numpy as np
D=sys.argv[1]; rows={}
for f in glob.glob(D+'/XAUUSDT-1m-*.zip'):
    z=zipfile.ZipFile(f)
    for l in csv.reader(io.TextIOWrapper(z.open(z.namelist()[0]))):
        if l[0].isdigit(): rows[int(l[0])//1000]=tuple(map(float,l[1:5]))
T=np.array(sorted(rows)); O,H,L,C=np.array([rows[t] for t in T]).T
S=T+7200                     # server time = UTC+2
print('bars',len(T),dt.datetime.utcfromtimestamp(T[0]),dt.datetime.utcfromtimestamp(T[-1]))
# M5 ATR(14, simple mean of true range) known at each M1 bar open
b=S//300; st=np.r_[0,np.flatnonzero(np.diff(b))+1]; en=np.r_[st[1:],len(T)]
h5=np.maximum.reduceat(H,st); l5=np.minimum.reduceat(L,st); c5=C[en-1]
pc=np.r_[c5[0],c5[:-1]]; tr=np.maximum(h5,pc)-np.minimum(l5,pc)
cs=np.cumsum(np.r_[0,tr]); atr=np.full(len(tr),np.nan); atr[14:]=(cs[14:-1]-cs[:-15])/14   # bars before this one
A=np.repeat(atr,en-st)
wd=((S//86400)+3)%7; hr=(S%86400)//3600; day=S//86400
ok=(wd<5)&(hr>=3)&(hr<21)
SP=0.15
def run(mode,sl,tp,imp=1.5,t0=0,t1=9e18,maxn=10,cool=5,hold=120):
    i=np.searchsorted(T,t0)+20; n1=np.searchsorted(T,t1); res=[];days=[]
    d=0;a=bb=0.;end=0;nday=-1;cnt=0;free=0
    while i<n1:                       # i = bar just opened, i-1 last closed
        at=A[i]
        if day[i]!=nday: nday=day[i];cnt=0
        fresh=False
        if d and T[i]>end: d=0
        mv=C[i-1]-O[i-5]
        if at>0 and abs(mv)>=imp*at:
            x=1 if mv>0 else -1
            if x!=d: a=O[i-5];bb=C[i-1];fresh=True
            d=x;end=T[i]+1200
        if d:
            bb=max(bb,H[i-5:i].max()) if d>0 else min(bb,L[i-5:i].min())
        s=0
        if d and ok[i] and i>=free and cnt<maxn:
            ln=abs(bb-a);bk=abs(bb-C[i-1]);w=(C[i-1]-O[i-1])*d>0
            if ln>0:
                if mode==13 and fresh: s=d
                elif mode==14 and not fresh and w and .3*ln<=bk<=.6*ln: s=d
                elif mode==15 and not fresh and not w and bk<=.4*ln and (C[i-1]<L[i-2] if d>0 else C[i-1]>H[i-2]): s=-d
        if not s: i+=1;continue
        e=O[i]+(SP if s>0 else 0)     # prices are bid; buy at ask
        SLp=e-s*sl;TPp=e+s*tp;j=i;r=None
        while j<n1 and j-i<hold:
            hi=H[j]+(0 if s>0 else SP);lo=L[j]+(0 if s>0 else SP)
            if (lo<=SLp if s>0 else hi>=SLp): r=-sl;break      # stop first when both are touched
            if (hi>=TPp if s>0 else lo<=TPp): r=tp;break
            j+=1
        if r is None: j=min(j,n1-1);r=s*((C[j]+(0 if s>0 else SP))-e)
        res.append(r);days.append(day[i]);cnt+=1;d=0
        # keep impulse bookkeeping simple: skip to the bar after exit + cooldown
        free=j+1+cool;i=j+1
    return np.array(res),np.array(days)
if __name__=='__main__':
    u=lambda y,m,dd=1:dt.datetime(y,m,dd,tzinfo=dt.timezone.utc).timestamp()
    P=[('Dec-Apr',u(2025,12),u(2026,5)),('May-Aug',u(2026,5),u(2026,9)),('Sep-Dec',u(2026,9),u(2026,12,28))]
    for imp in (1.5,2.5):
        for m in (13,14,15):
            for sl in (3,4.5,6):
                for tp in (2,3,5):
                    o=[]
                    for n,x,y in P:
                        r,dd=run(m,sl,tp,imp,x,y);k=max(1,len(set(dd)))
                        o.append('%s n=%d %.1f/day win=%.0f%% %+.0f$'%(n,len(r),len(r)/k,100*(r>0).mean() if len(r) else 0,r.sum()))
                    print('imp%.1f m%d sl%.1f tp%d need=%.0f%% | '%(imp,m,sl,tp,100*sl/(sl+tp))+' | '.join(o),flush=True)
