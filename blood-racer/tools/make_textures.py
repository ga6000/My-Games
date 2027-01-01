# The one texture: six grey tiles in a strip (stone, brick, machine, hide, stains, drips). Colours come from the mesh.
import numpy as np, os
from PIL import Image
r=np.random.default_rng(4); N=128
def noise(cell):
    g=r.random((N//cell,N//cell)); return np.kron(g,np.ones((cell,cell)))
def soft(cell):   # smooth tiling noise
    g=r.random((N//cell,N//cell)); k=N//cell
    y,x=np.mgrid[0:N,0:N]/cell; i=y.astype(int); j=x.astype(int); a=y-i; b=x-j; a=a*a*(3-2*a); b=b*b*(3-2*b)
    f=lambda u,v:g[u%k,v%k]
    return (f(i,j)*(1-a)+f(i+1,j)*a)*(1-b)+(f(i,j+1)*(1-a)+f(i+1,j+1)*a)*b
base=lambda:0.3*noise(1)+0.3*noise(2)+0.2*noise(4)+0.2*soft(32)
yy,xx=np.mgrid[0:N,0:N]
def cracks(t,n,l,v):
    for _ in range(n):
        x,y=r.integers(0,N,2); dx=r.choice([-1,1])
        for _ in range(l):
            t[y%N,x%N]=v; t[(y+1)%N,x%N]*=.82; x+=dx*r.integers(0,2); y+=r.integers(-1,2)
            if r.random()<.06: dx=-dx
def pits(t,n,v):
    for _ in range(n):
        x,y=r.integers(0,N,2); s=r.integers(1,4); t[np.ix_(np.arange(y,y+s)%N,np.arange(x,x+s+1)%N)]*=v
out=[]
t=0.66+0.34*base(); cracks(t,13,46,.3); pits(t,90,.72); out.append(t)                       # stone
t=0.62+0.38*base(); row=yy//16; off=(row%2)*16                                              # brick
t*=(0.84+0.16*r.random((8,9)))[row,((xx+off)//32)%9]
t[(yy%16)<2]=.24; t[((xx+off)%32)<2]=.24; t[((yy%16)==2)|(((xx+off)%32)==2)]*=1.2
cracks(t,7,30,.3); pits(t,130,.66); out.append(t)
t=0.5+0.3*base(); t[(xx%32)<3]=.2; t[(xx%32)==3]=1; t[(yy%64)<4]=.26                          # machine
t[((xx%32-10)**2+(yy%64-12)**2)<9]=1; t[((xx%32-10)**2+(yy%64-15)**2)<7]=.25; pits(t,150,.6); out.append(t)
v=np.sin(xx*2*np.pi/N*5+np.sin(yy*2*np.pi/N*2)*2+2*soft(32)*2)                               # hide
t=.5+.28*base()+.2*v; t[np.abs(v)<.14]=.22; pits(t,80,.7); out.append(t)
s=soft(32)*.5+soft(16)*.3+soft(8)*.2; t=np.clip(.45+(s-.3)*2.2,.42,1)                         # stains
t[(s>.44)&(s<.455)]*=.78; out.append(t+.06*noise(1)-.03)
t=np.ones((N,N))                                                                            # drips
for _ in range(34):
    x=r.integers(0,N); l=r.integers(24,118); y0=r.integers(0,N); w=r.integers(1,5)
    for k in range(l):
        t[(y0+k)%N,np.arange(x,x+max(1,int(w*(1-k/l)+1)))%N]*=.62+.3*k/l
out.append(np.clip(t,.35,1)*(0.9+.1*noise(2)))
a=(np.clip(np.hstack(out),0,1)*255).astype('uint8')
Image.fromarray(a).convert('RGB').save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','art.png'))
