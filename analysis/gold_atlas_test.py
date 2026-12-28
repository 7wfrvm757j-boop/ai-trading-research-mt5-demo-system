import sys,json; sys.path.insert(0, sys.argv[1])  # path to awesome-claude-trading/code
import numpy as np,pandas as pd, qtlib as q
def load(f):
    r=json.load(open(f))['chart']['result'][0]; d=pd.DataFrame(r['indicators']['quote'][0],index=pd.to_datetime(r['timestamp'],unit='s')).dropna(subset=['open','high','low','close']); return d[~d.index.duplicated()]
D=load(sys.argv[2]); D.index=D.index.normalize(); D=D[~D.index.duplicated()]
H=load(sys.argv[3]); H4=H.resample('4h').agg(dict(open='first',high='max',low='min',close='last')).dropna()
print('D1',D.index[0].date(),D.index[-1].date(),len(D),'| H1',H.index[0].date(),len(H),'| H4',len(H4))
def donch(d,n,m,longonly=False):
    hi=d.high.rolling(n).max().shift(1);lo=d.low.rolling(n).min().shift(1);xh=d.high.rolling(m).max().shift(1);xl=d.low.rolling(m).min().shift(1)
    p=0;o=[]
    for c,a,b,x,y in zip(d.close,hi,lo,xh,xl):
        if c>a:p=1
        elif c<b:p=0 if longonly else -1
        elif p==1 and c<y:p=0
        elif p==-1 and c>x:p=0
        o.append(p)
    return pd.Series(o,d.index,dtype=float)
def hf(s,h): return (s.ffill(limit=h-1) if h>1 else s).fillna(0)
def soup(d,n=20,hold=5):
    hi=d.high.rolling(n).max().shift(1);lo=d.low.rolling(n).min().shift(1)
    s=np.where((d.high>hi)&(d.close<hi),-1.,np.where((d.low<lo)&(d.close>lo),1.,np.nan)); return pd.Series(s,d.index).ffill(limit=hold-1).fillna(0)
def streak(d,n=3,hold=1):
    u=np.sign(d.close.diff()); s=u.rolling(n).sum(); return hf(pd.Series(np.where(s==n,-1.,np.where(s==-n,1.,np.nan)),d.index),hold)
def run(name,d,w,ann,cost=2.0):
    q.TRADING_DAYS=ann
    r=q.backtest(d[['close']],w.to_frame('close'),cost); k=int(len(r)*.7)
    a,b,g=q.stats(r.net),q.stats(r.net.iloc[k:]),q.stats(r.net.iloc[:k])
    print(f"{name:34s} yrs {a['years']:5} | full CAGR {a['CAGR %']:6} Sh {a['Sharpe']:5} t {a['t-stat']:5} DD {a['MaxDD %']:6} | first70 Sh {g['Sharpe']:5} | last30 Sh {b['Sharpe']:5} CAGR {b['CAGR %']:6} | turn/yr {r.turnover.mean()*ann:.0f}")
one=lambda d:pd.Series(1.,d.index)
c=D.close; r=c.pct_change(); vol=r.ewm(span=60).std()*252**.5
run('buy & hold D1',D,one(D),252)
run('repo: TSMOM 12m L/S vol10',D,q.rebalance_monthly((np.sign(c/c.shift(252)-1)*.10/vol).clip(-1,1).fillna(0).to_frame('close')).close,252)
run('repo: 10-month MA filter',D,q.rebalance_monthly((c>c.rolling(210).mean()).astype(float).to_frame('close')).close,252)
run('repo: MA50 trend (crypto rule)',D,(c>c.rolling(50).mean()).astype(float),252)
run('repo: short-term reversal 5d',D,-np.sign(c/c.shift(5)-1).fillna(0),252)
run('atlas14/21: Donchian D1 20/10 L/S',D,donch(D,20,10),252)
run('atlas21: Turtle D1 55/20 L/S',D,donch(D,55,20),252)
run('atlas21: Turtle D1 55/20 long only',D,donch(D,55,20,True),252)
run('atlas31: Turtle Soup D1',D,soup(D),252)
run('atlas17: streak fade 3d, hold 1',D,streak(D,3,1),252)
run('atlas17: streak fade 4d, hold 2',D,streak(D,4,2),252)
aH=int(len(H)/((H.index[-1]-H.index[0]).days/365.25)); a4=int(len(H4)/((H4.index[-1]-H4.index[0]).days/365.25))
run('buy & hold H1',H,one(H),aH)
run('atlas14: Donchian H4 20/10 L/S',H4,donch(H4,20,10),a4)
run('atlas14: Donchian H4 55/20 L/S',H4,donch(H4,55,20),a4)
run('atlas14: Donchian H1 20/10 L/S',H,donch(H,20,10),aH)
run('atlas14: Donchian H1 55/20 L/S',H,donch(H,55,20),aH)
run('atlas31: Turtle Soup H4',H4,soup(H4),a4)
