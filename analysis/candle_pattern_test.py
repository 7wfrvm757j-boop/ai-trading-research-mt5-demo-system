"""Do candle patterns on gold predict anything after spread? usage: candle_pattern_test.py <dir with XAUUSDT-1m zips> <tf minutes>"""
import sys,zipfile,glob,csv,io,datetime as dt
import numpy as np
D,TF=sys.argv[1],int(sys.argv[2]); rows={}
for f in glob.glob(D+'/XAUUSDT-1m-*.zip'):
    z=zipfile.ZipFile(f)
    for l in csv.reader(io.TextIOWrapper(z.open(z.namelist()[0]))):
        if l[0].isdigit(): rows[int(l[0])//1000]=tuple(map(float,l[1:5]))
T=np.array(sorted(rows)); O,H,L,C=np.array([rows[t] for t in T]).T
S=T+7200; b=S//(60*TF); st=np.r_[0,np.flatnonzero(np.diff(b))+1]; en=np.r_[st[1:],len(T)]
o=O[st];h=np.maximum.reduceat(H,st);l=np.minimum.reduceat(L,st);c=C[en-1];n=len(o)
pc=np.r_[c[0],c[:-1]]; tr=np.maximum(h,pc)-np.minimum(l,pc); cs=np.cumsum(np.r_[0,tr]); atr=np.full(n,np.nan); atr[14:]=(cs[15:]-cs[1:-14])/14
def ema(x,k):
    r=np.empty(n);a=2/(k+1);r[0]=x[0]
    for i in range(1,n): r[i]=r[i-1]+a*(x[i]-r[i-1])
    return r
e50=ema(c,50);e200=ema(c,200)
sh=lambda x,k:np.r_[np.full(k,np.nan),x[:-k]]
W=20; w=np.lib.stride_tricks.sliding_window_view
hh=np.r_[np.full(W,np.nan),w(h,W).max(1)[:-1]]; ll=np.r_[np.full(W,np.nan),w(l,W).min(1)[:-1]]   # previous 20 bars
body=np.abs(c-o);rng=np.maximum(h-l,1e-9);up=h-np.maximum(o,c);lo=np.minimum(o,c)-l
o1,c1,h1,l1=sh(o,1),sh(c,1),sh(h,1),sh(l,1); big=rng>=0.8*atr
P={
 'engulf':((c>o)&(c1<o1)&(c>=o1)&(o<=c1)&big, (c<o)&(c1>o1)&(c<=o1)&(o>=c1)&big),
 'pinbar':((lo>=.6*rng)&big, (up>=.6*rng)&big),
 'sweep20':((l<ll)&(c>ll)&(c>o), (h>hh)&(c<hh)&(c<o)),
 'bigbar':((c-o>=.7*rng)&(rng>=1.8*atr), (o-c>=.7*rng)&(rng>=1.8*atr)),
 'break20':((c>hh)&(c>o)&big, (c<ll)&(c<o)&big),
 'three':((c>o)&(c1>o1)&(sh(c,2)>sh(o,2))&(c>c1)&(c1>sh(c,2)), (c<o)&(c1<o1)&(sh(c,2)<sh(o,2))&(c<c1)&(c1<sh(c,2))),
 'inside_break':((h1<sh(h,2))&(l1>sh(l,2))&(c>h1), (h1<sh(h,2))&(l1>sh(l,2))&(c<l1)),
}
tb=np.where((e50>e200)&(c>e50),1,np.where((e50<e200)&(c<e50),-1,0))
hr=(S[en-1]+60)%86400//3600; wd=((S[en-1]//86400)+3)%7; good=(wd<5)&(hr!=0)&(np.arange(n)>250)&(np.arange(n)<n-30)
u=lambda y,m,d=1:dt.datetime(y,m,d,tzinfo=dt.timezone.utc).timestamp()
per=np.digitize(T[en-1],[u(2026,5),u(2026,9)]); SP=.15; HOLD=TF*24; res=[]
def trade(i,s,k):
    j=en[i]; e=O[j]+(SP if s>0 else 0)
    sl=(l[i]-.1*atr[i]) if s>0 else (h[i]+.1*atr[i]+SP); d=max(1.5,(e-sl)*s)
    q=0 if s>0 else SP; hi=H[j:j+HOLD]+q; lw=L[j:j+HOLD]+q
    a=(lw<=e-d) if s>0 else (hi>=e+d); ia=a.argmax() if a.any() else 10**9
    out=[]
    for r in k:
        t=(hi>=e+r*d) if s>0 else (lw<=e-r*d); it=t.argmax() if t.any() else 10**9
        out.append(-d if ia<=it and ia<10**9 else r*d if it<10**9 else s*(C[min(j+HOLD-1,len(C)-1)]+q-e))
    return out,j+min(ia,HOLD)
K=(1,1.5,2)
for nm,(bu,be) in P.items():
    sg=np.where(bu&good,1,np.where(be&good,-1,0)); ix=np.flatnonzero(sg)
    f=(c[np.minimum(ix+3,n-1)]-c[ix])*sg[ix]; R=np.array([trade(i,sg[i],K)[0] for i in ix]); 
    for ctx in ('all','trend','against'):
        for ses in ('day','night'):
            m=np.ones(len(ix),bool) if ctx=='all' else tb[ix]==(sg[ix] if ctx=='trend' else -sg[ix])
            ng=(hr[ix]>=20)|(hr[ix]<4); m&=ng if ses=='night' else ~ng
            if m.sum()<60: continue
            p=per[ix]; s='%s M%d %-12s %-7s %-5s n=%5d right_after_3_bars=%.0f%%'%('',TF,nm,ctx,ses,m.sum(),100*(f[m]>0).mean())
            for q,r in enumerate(K):
                v=[R[m&(p==z),q].sum() for z in range(3)]; s+=' | %.1fR %+.0f %+.0f %+.0f%s'%(r,*v,' <<' if min(v)>0 else '')
            print(s)
