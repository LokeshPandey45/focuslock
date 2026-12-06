import numpy as np, subprocess
from scipy.signal import fftconvolve
SR=44100
F0=136.1
def env_formants(t_rel):
    # returns list of (freq, bandwidth, gain) for the vowel at relative time in one Om (0..1)
    A=[(750,110,1.0),(1150,120,0.55),(2600,180,0.18)]
    U=[(350,80,1.0),(750,100,0.35),(2400,180,0.06)]
    M=[(250,60,1.0),(1100,200,0.05),(2500,250,0.01)]
    def mix(p,q,x): return [(a[0]*(1-x)+b[0]*x, a[1]*(1-x)+b[1]*x, a[2]*(1-x)+b[2]*x) for a,b in zip(p,q)]
    if t_rel<0.25: return A
    if t_rel<0.40: return mix(A,U,(t_rel-0.25)/0.15)
    if t_rel<0.50: return U
    if t_rel<0.62: return mix(U,M,(t_rel-0.50)/0.12)
    return M
def om(dur=6.5, seed=0):
    rng=np.random.default_rng(seed)
    n=int(dur*SR); t=np.arange(n)/SR
    vib=1+0.004*np.sin(2*np.pi*5.2*t+rng.uniform(0,6))+0.002*np.sin(2*np.pi*0.7*t)
    phase=2*np.pi*np.cumsum(F0*vib)/SR
    # control points every 20 ms
    cps=np.arange(0,n,int(0.02*SR)); rel=cps/n
    out=np.zeros(n)
    K=int(4200//F0)
    for k in range(1,K+1):
        fk=k*F0
        amp_cp=np.array([sum(g*np.exp(-0.5*((fk-f)/b)**2) for f,b,g in env_formants(r)) for r in rel])
        amp_cp*= (1/k)**0.9   # glottal tilt
        hum=np.clip((rel-0.5)/0.12,0,1)
        amp_cp*= (1-hum) + hum*np.exp(-(fk/420)**2)   # closed-mouth hum: dark, nasal
        amp=np.interp(np.arange(n),cps,amp_cp)
        out+=amp*np.sin(k*phase+rng.uniform(0,6))
    # loudness envelope: attack, sustain, hum fades
    e=np.ones(n); a=int(0.35*SR); e[:a]=np.linspace(0,1,a)**1.5
    r=np.arange(n)/n; e*=np.where(r<0.62,1,1-0.35*(r-0.62)/0.38)
    rel_tail=int(1.2*SR); e[-rel_tail:]*=np.linspace(1,0,rel_tail)**1.3
    return out*e
def reverb(x, secs=2.2, wet=0.28):
    n=int(secs*SR); ir=np.random.default_rng(9).standard_normal(n)*np.exp(-np.linspace(0,7,n))
    ir/=np.sqrt((ir**2).sum())
    y=fftconvolve(x,ir)[:len(x)]
    return x*(1-wet)+y*wet*3
def drone(n, f=F0):
    t=np.arange(n)/SR
    d=(0.5*np.sin(2*np.pi*f/2*t)+0.35*np.sin(2*np.pi*f*0.75*t*1.0)+0.25*np.sin(2*np.pi*f*t)
       +0.12*np.sin(2*np.pi*f*1.5*t+0.3*np.sin(2*np.pi*0.2*t)))
    return d*(0.85+0.15*np.sin(2*np.pi*0.09*t))
def save(name, st):
    fadeN=int(2*SR); r=np.linspace(0,1,fadeN)
    st[:fadeN]*=r[:,None]; st[-fadeN:]*=r[::-1][:,None]
    st=st/np.max(np.abs(st))*0.6
    subprocess.run(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(SR),"-ac","2","-i","-","-c:a","libmp3lame","-b:a","192k",name],
                   input=(st*32767).astype(np.int16).tobytes(),check=True)
total=32; n=total*SR
voice=np.zeros(n); pos=int(0.8*SR); i=0
while pos+int(6.5*SR)<n:
    o=om(6.5,seed=i); voice[pos:pos+len(o)]+=o; pos+=len(o)+int(1.0*SR); i+=1
voice=reverb(voice/np.max(np.abs(voice)))
dr=drone(n)*0.16
save("Om_Chant_136Hz.mp3", np.stack([voice+dr, voice+dr],1))
t=np.arange(n)/SR
L=np.sin(2*np.pi*F0*t); R=np.sin(2*np.pi*(F0+10)*t)
save("Om_with_Alpha_10Hz_Binaural.mp3", np.stack([voice*0.8+dr+L*0.22, voice*0.8+dr+R*0.22],1))
