# Makes every sound in the game from scratch. Run: python3 tools/make_sounds.py
import numpy as np, wave, os
SR=22050; rng=np.random.default_rng(4)
out=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','sounds')
def t(d): return np.arange(int(SR*d))/SR
def save(n,x,peak=.8):
    x=np.asarray(x,float); x=x/max(1e-9,np.abs(x).max())*peak
    w=wave.open(f'{out}/{n}.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def sweep(f0,f1,d,shape='sin',k=1.):
    u=t(d); f=f0*(f1/f0)**((u/d)**k); p=2*np.pi*np.cumsum(f)/SR
    return {'sin':np.sin(p),'sq':np.sign(np.sin(p))*.6,'tri':2/np.pi*np.arcsin(np.sin(p)),'saw':((p/np.pi)%2-1)*.7}[shape]
def env(d,a=.004,r=6.): u=t(d); return np.minimum(u/a,1)*np.exp(-r*u/d)
def lp(x,f):
    a=1-np.exp(-2*np.pi*np.asarray(f)/SR); a=np.broadcast_to(a,x.shape); y=np.empty_like(x); s=0.
    for i in range(len(x)): s+=a[i]*(x[i]-s); y[i]=s
    return y
def noise(d): return rng.uniform(-1,1,int(SR*d))
def mix(*xs):
    n=max(len(x) for x in xs); y=np.zeros(n)
    for x in xs: y[:len(x)]+=x
    return y
def late(x,s): return np.concatenate([np.zeros(int(SR*s)),x])
def bell(f,d=.5): return env(d,.002,6)*(np.sin(2*np.pi*f*t(d))+.45*np.sin(2*np.pi*f*2.76*t(d))*np.exp(-9*t(d))+.3*np.sin(2*np.pi*f*2*t(d)))
save('jump',sweep(260,620,.14,'tri')*env(.14,.003,4),.5)
save('jump2',mix(sweep(420,980,.16,'tri')*env(.16,.003,4),.3*noise(.1)*env(.1)),.5)
save('dash',lp(noise(.26),np.linspace(5000,600,int(SR*.26)))*env(.26,.01,4),.7)
save('swing',lp(noise(.16),np.linspace(900,4200,int(SR*.16)))*env(.16,.03,4),.5)
save('zip',mix(sweep(300,1500,.18,'saw')*env(.18,.01,2)*.5,lp(noise(.18),4000)*env(.18,.02,3)),.5)
save('hit',mix(sweep(900,180,.12,'sq')*env(.12),noise(.05)*env(.05),bell(880,.3)*.7),.75)
save('note',bell(523.25,.55),.6)
save('ring',mix(bell(783.99,.7),late(bell(1174.66,.6)*.6,.05)),.6)
save('slam',mix(sweep(150,32,.6)*env(.6,.002,5)*1.5,lp(noise(.5),np.linspace(2400,120,int(SR*.5)))*env(.5,.002,6)),.95)
save('land',mix(sweep(130,55,.12)*env(.12),lp(noise(.08),900)*env(.08)*.5),.5)
save('squish',mix(lp(noise(.14),np.linspace(2600,300,int(SR*.14)))*env(.14,.004,5),sweep(240,90,.12,'tri')*env(.12)*.7),.55)
save('blood',sweep(700,1250,.07)*env(.07,.003,4),.35)
save('bump',mix(sweep(210,70,.22,'sq')*env(.22)*.8,noise(.06)*env(.06)*.5),.6)
save('boing',sweep(180,760,.3,'tri',.5)*env(.3,.003,4)*(1+.3*np.sin(2*np.pi*26*t(.3))),.7)
save('hurt',mix(sweep(320,70,.35,'saw')*env(.35),noise(.12)*env(.12)*.6),.7)
save('die',mix(sweep(420,38,.7,'saw')*env(.7,.003,3),lp(noise(.6),700)*env(.6)*.8),.8)
def arp(fs,g,d): return mix(*[late(bell(f,d),i*g) for i,f in enumerate(fs)])
save('item0',arp([523.25,659.25,783.99],.055,.35),.6)
save('item1',arp([523.25,659.25,783.99,1046.5],.055,.45),.65)
save('item2',mix(arp([392,523.25,659.25,783.99,1046.5,1318.5],.06,.8),sweep(98,98,.9,'saw')*env(.9,.01,3)*.25),.75)
save('pair',mix(arp([311.13,392,466.16,622.25,783.99,932.33,1244.5],.05,1.0),sweep(77.8,155.6,1.0,'saw')*env(1.0,.02,2)*.4,late(noise(.5)*env(.5)*.15,.3)),.85)
save('undying',mix(arp([261.63,392,523.25,659.25,783.99,1046.5,1568],.07,1.2),sweep(65,130,1.2,'saw')*env(1.2,.05,2)*.35),.85)
save('finish',mix(arp([392,523.25,659.25,783.99],.09,.9),late(mix(bell(1046.5,1.2),bell(1318.5,1.2)*.7,bell(783.99,1.2)*.6),.38)),.8)
save('tick',sweep(880,860,.06,'tri')*env(.06),.4)
save('go',mix(sweep(1318,1318,.35,'tri')*env(.35),sweep(659,659,.35)*env(.35)),.6)
save('no',sweep(200,150,.16,'sq')*env(.16,.003,3),.4)
save('chain',lp(noise(.4),2600)*(.4+.6*(np.sin(2*np.pi*22.5*t(.4))>.3))*.6,.35)
save('swirl',mix(sweep(260,1400,.45,'tri')*env(.45,.02,3)*(1+.5*np.sin(2*np.pi*14*t(.45))),lp(noise(.45),np.linspace(800,5000,int(SR*.45)))*env(.45,.08,2)*.7),.6)
save('star',mix(bell(1046.5,.8),late(bell(1568,.7)*.7,.07)),.6)
# --- music: 16 bars at 150 BPM in D minor. `beat` always plays; `rush` comes in as flow builds.
BPM=150; s16=60/BPM/4; bars=16; N=int(round(SR*s16*16*bars))
def put(y,x,at):
    i=int(round(at*SR)); idx=(np.arange(len(x))+i)%N; np.add.at(y,idx,x)
m=lambda n:440*2**((n-69)/12)
kick=sweep(160,42,.22,'sin',.35)*env(.22,.001,4); hat=(lambda x:x-lp(x,6000))(noise(.05))*env(.05,.001,6); snr=mix(lp(noise(.2),5200)*env(.2,.001,6),sweep(230,160,.1)*env(.1)*.7)
roots=[38,38,34,36]*4     # D D Bb C
bass=np.zeros(N);drum=np.zeros(N);pad=np.zeros(N);arp_=np.zeros(N);lead=np.zeros(N);hats=np.zeros(N)
pat=[0,None,0,12,None,0,10,None,0,None,0,12,None,7,10,12]
def pluck(f,d,cut,r=5): 
    x=sweep(f,f,d,'saw')+.5*sweep(f*1.006,f*1.006,d,'saw'); return lp(x,cut*np.exp(-5*t(d)/d)+180)*env(d,.003,r)
cache={}
def P(n,d,c):
    k=(n,d,c)
    if k not in cache: cache[k]=pluck(m(n),d,c)
    return cache[k]
mel=[74,None,77,None,81,None,79,77, None,74,None,72,74,None,None,69]
for b in range(bars):
    r=roots[b]; B=b*16*s16
    minor=r==38; ch=[r+24,r+(27 if minor else 28),r+31,r+36]
    for i in range(16):
        T=B+i*s16
        if pat[i] is not None: put(bass,P(r+pat[i],s16*1.6,900),T)
        if i in (0,6,10) or (b%4==3 and i==14): put(drum,kick,T)
        if i in (4,12): put(drum,snr*.75,T)
        put(hats,hat*(.5 if i%2 else .9),T)
        put(arp_,P(ch[[0,1,2,3,2,1,2,3][i%8]]+(12 if i%4==3 else 0),s16*1.8,2600)*.5,T)
        n=mel[i]
        if n and b%8>=4: put(lead,P(n+(12 if b>=12 else 0),s16*3,3400)*.55,T)
    for n in ch[:3]:
        d=s16*16; x=(sweep(m(n),m(n),d,'tri')+sweep(m(n)*1.004,m(n)*1.004,d,'tri'))*np.minimum(1,np.minimum(t(d)/.15,(d-t(d))/.15)); put(pad,x*.16,B)
duck=np.ones(N)
save('music_beat',np.tanh(1.1*(.75*drum+.55*bass+pad+.12*hats)),.8)
save('music_rush',np.tanh(1.1*(.35*hats+.6*arp_+.7*lead)),.65)
print(N/SR,'s loop')
