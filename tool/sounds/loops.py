"""Seamless 60 s loops for the app (AAC .m4a). Every periodic part completes whole cycles in 60 s;
noise beds are crossfaded end->start; reverb is circular so the tail wraps into the start."""
import numpy as np, subprocess, os
from scipy.signal import fftconvolve
import gen, om
SR=44100; L=60; n=L*SR; t=np.arange(n)/SR
os.makedirs('loops', exist_ok=True)

def loop_noise(fn, seed):
    x=fn(n+2*SR, seed); x=x/np.max(np.abs(x))
    cf=2*SR; a=np.sqrt(np.linspace(0,1,cf)); b=np.sqrt(np.linspace(1,0,cf))
    head=x[:cf]*a + x[n:n+cf]*b
    y=x[:n].copy(); y[:cf]=head
    return y

def circ_reverb(x, secs=2.2, wet=0.28):
    m=int(secs*SR); ir=np.random.default_rng(9).standard_normal(m)*np.exp(-np.linspace(0,7,m)); ir/=np.sqrt((ir**2).sum())
    y=fftconvolve(np.concatenate([x[-m:],x]), ir)[m:m+len(x)]
    return x*(1-wet)+y*wet*3

def save(name, st, peak=0.5):
    st=st/np.max(np.abs(st))*peak
    out=f'loops/{name}.m4a'
    subprocess.run(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(SR),"-ac","2","-i","-",
                    "-c:a","aac","-b:a","96k",out], input=(st*32767).astype(np.int16).tobytes(), check=True)
    print(out, os.path.getsize(out)//1024, 'KB')

for f,name,car in [(6,'theta_6hz',200),(10,'alpha_10hz',200),(14,'beta_14hz',200),(20,'beta_20hz',210),(40,'gamma_40hz',220)]:
    bed=loop_noise(gen.brown, 1)*0.18
    save(name, np.stack([np.sin(2*np.pi*car*t)*0.8+bed, np.sin(2*np.pi*(car+f)*t)*0.8+bed],1))
save('brown_noise', np.stack([loop_noise(gen.brown,1), loop_noise(gen.brown,5)],1))
save('pink_noise', np.stack([loop_noise(gen.pink,2), loop_noise(gen.pink,6)],1))
save('rain', np.stack([loop_noise(gen.rain,3), loop_noise(gen.rain,7)],1))

# Om: 8 cycles of 7.5 s (6.5 s chant + 1 s rest) = 60 s
voice=np.zeros(n); cyc=int(7.5*SR)
for i in range(8):
    o=om.om(6.5, seed=i); s=i*cyc+int(0.5*SR); voice[s:s+len(o)]+=o[:n-s]
voice=circ_reverb(voice/np.max(np.abs(voice)))
F0=om.F0
drone=(0.5*np.sin(2*np.pi*F0/2*t)+0.35*np.sin(2*np.pi*F0*0.75*t)+0.25*np.sin(2*np.pi*F0*t)
       +0.12*np.sin(2*np.pi*F0*1.5*t+0.3*np.sin(2*np.pi*0.2*t)))*(0.85+0.15*np.sin(2*np.pi*0.1*t))*0.16
save('om_chant', np.stack([voice+drone, voice+drone],1), 0.6)
save('om_alpha_10hz', np.stack([voice*0.8+drone+np.sin(2*np.pi*F0*t)*0.22, voice*0.8+drone+np.sin(2*np.pi*(F0+10)*t)*0.22],1), 0.6)
