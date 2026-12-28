"""Robustness of the trend engulfing rule, one position at a time, max 10 trades a day. usage: engulf_trend_check.py <dir>"""
import sys
sys.argv=[sys.argv[0],sys.argv[1],'5']
src=open(__file__.replace('engulf_trend_check','candle_pattern_test')).read().split('K=(1,1.5,2)')[0]
exec(src)
bu,be=P['engulf']; day=S[en-1]//86400
def sim(R=2,sp=.15,hold=HOLD,sig=None,dmax=1e9,hours=None,minbig=.8,rev=1):
    global SP; SP=sp
    g=np.where(bu&good&(tb==1)&(rng>=minbig*atr),1,np.where(be&good&(tb==-1)&(rng>=minbig*atr),-1,0))
    if hours is not None: g=np.where(np.isin(hr,hours),g,0)
    free=0;out=[];cnt={}
    for i in np.flatnonzero(g):
        if en[i]<free or cnt.get(day[i],0)>=10: continue
        s=g[i]*rev; d=max(1.5,((O[en[i]]+(sp if s>0 else 0))-(l[i]-.1*atr[i]) if s>0 else (h[i]+.1*atr[i]+sp)-O[en[i]]))
        if d>dmax: continue
        r,j=trade(i,s,(R,)); 
        # exit time: recompute for target too
        q=0 if s>0 else sp; e=O[en[i]]+(sp if s>0 else 0); hi=H[en[i]:en[i]+hold]+q; lw=L[en[i]:en[i]+hold]+q
        x=((lw<=e-d)|(hi>=e+R*d)) if s>0 else ((hi>=e+d)|(lw<=e-R*d)); free=en[i]+(x.argmax() if x.any() else hold)+1
        out.append((per[i],r[0],d,day[i],hr[i])); cnt[day[i]]=cnt.get(day[i],0)+1
    return np.array(out)
def show(t,a):
    r=a[:,1]; dd=(np.maximum.accumulate(np.cumsum(r))-np.cumsum(r)).max(); u=r/a[:,2]
    print('%-26s n=%4d %.1f/day win=%.0f%% | %s | $/trade %.2f t=%.1f | R/trade %.3f t=%.1f | maxDD %.0f avgSL %.1f'%(t,len(r),len(r)/len(set(a[:,3])),100*(r>0).mean(),' '.join('%+.0f'%r[a[:,0]==z].sum() for z in range(3)),r.mean(),r.mean()/r.std()*len(r)**.5,u.mean(),u.mean()/u.std()*len(u)**.5,dd,a[:,2].mean()))
for R in (.7,1,1.5,2,3): show('R=%.1f'%R,sim(R))
for sp in (.25,.35): show('R=2 spread %.2f'%sp,sim(2,sp)); show('R=1 spread %.2f'%sp,sim(1,sp))
for m in (.6,1,1.3): show('R=2 min size %.1f ATR'%m,sim(2,minbig=m))
for dm in (5,8): show('R=2 stop<=%d'%dm,sim(2,dmax=dm))
show('R=2 night 20-04',sim(2,hours=[20,21,22,23,1,2,3])); show('R=2 day 04-20',sim(2,hours=list(range(4,20))))
a=sim(2); m=np.array([dt.datetime.utcfromtimestamp(x*86400).month for x in a[:,3]]); print('by month',{int(k):int(a[m==k,1].sum()) for k in [12,1,2,3,4,5,6,7,8,9,10,11]})
# placebo: same number of trend-side entries at random bars
rs=np.random.default_rng(1); base=a[:,1].sum(); pool=np.flatnonzero(good&(tb!=0)&(rng>=.8*atr)); z=[]
for k in range(60):
    ix=rs.choice(pool,len(a),replace=False); z.append(sum(trade(i,tb[i],(2,))[0][0] for i in ix))
print('placebo mean %.0f sd %.0f, rule %.0f, share of placebo >= rule %.2f'%(np.mean(z),np.std(z),base,np.mean(np.array(z)>=base)))
