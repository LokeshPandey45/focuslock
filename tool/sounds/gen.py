import numpy as np, subprocess, sys
from scipy.signal import lfilter, butter
SR=44100
def fade(x, s=2.0):
    n=int(s*SR); r=np.linspace(0,1,n)
    x[:n]*=r[:,None] if x.ndim==2 else r; x[-n:]*=r[::-1][:,None] if x.ndim==2 else r[::-1]; return x
def brown(n, seed=1):
    w=np.random.default_rng(seed).standard_normal(n)
    b=lfilter([1],[1,-0.995],w); b-=b.mean(); return b/np.max(np.abs(b))
def pink(n, seed=2):
    w=np.random.default_rng(seed).standard_normal(n)
    b=[0.049922035,-0.095993537,0.050612699,-0.004408786]; a=[1,-2.494956002,2.017265875,-0.522189400]
    p=lfilter(b,a,w); return p/np.max(np.abs(p))
def rain(n, seed=3):
    rng=np.random.default_rng(seed)
    base=pink(n,seed)*0.5
    hb,ha=butter(2,1500/(SR/2),'high'); hiss=lfilter(hb,ha,rng.standard_normal(n)); hiss/=np.max(np.abs(hiss))
    drops=np.zeros(n)
    for i in rng.integers(0,n-2000,int(n/SR*60)):
        L=rng.integers(200,900); drops[i:i+L]+=rng.uniform(.2,1)*np.exp(-np.linspace(0,8,L))*rng.standard_normal(L)
    db,da=butter(2,[800/(SR/2),6000/(SR/2)],'band'); drops=lfilter(db,da,drops); drops/=np.max(np.abs(drops))
    return base*0.6+hiss*0.25+drops*0.35
def save(name, st, secs):
    st=fade(st); st=st/np.max(np.abs(st))*0.5
    pcm=(st*32767).astype(np.int16).tobytes()
    subprocess.run(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(SR),"-ac","2","-i","-","-c:a","libmp3lame","-b:a","192k",name],input=pcm,check=True)
secs=30; n=secs*SR; t=np.arange(n)/SR
for f,label,car in [(6,"Theta_6Hz_Relax_Revision",200),(10,"Alpha_10Hz_Calm_Study",200),(14,"Beta_14Hz_Focus",200),(20,"Beta_20Hz_Deep_Focus",210),(40,"Gamma_40Hz_Peak_Concentration",220)]:
    L=np.sin(2*np.pi*car*t); R=np.sin(2*np.pi*(car+f)*t)
    bed=brown(n)*0.18
    st=np.stack([L*0.8+bed, R*0.8+bed],1)
    save(f"Binaural_{label}.mp3", st, secs)
b=brown(n); save("Noise_Brown.mp3", np.stack([b,brown(n,5)],1), secs)
p=pink(n); save("Noise_Pink.mp3", np.stack([p,pink(n,6)],1), secs)
r=rain(n); save("Noise_Rain.mp3", np.stack([r,rain(n,7)],1), secs)
