"""Procedural, copyright-free focus music: seamless 60 s loops."""
import numpy as np, subprocess, os
from scipy.signal import butter, lfilter, fftconvolve
SR=44100; L=60; N=L*SR
rng=np.random.default_rng(7)
def midi(m): return 440*2**((m-69)/12)
def env_adsr(n, a=0.01, d=0.2, s=0.6, r=0.3):
    t=np.arange(n)/SR; dur=n/SR
    e=np.where(t<a, t/a, np.where(t<a+d, 1-(1-s)*(t-a)/d, s))
    rel=np.clip((dur-t)/r,0,1); return e*rel
def place(buf, sig, start):
    s=int(start*SR)%N; n=len(sig)
    end=s+n
    if end<=N: buf[s:end]+=sig
    else: k=N-s; buf[s:]+=sig[:k]; buf[:n-k]+=sig[k:]   # wrap -> seamless loop
def circ_reverb(x, secs=2.5, wet=0.25, seed=3):
    m=int(secs*SR); ir=np.random.default_rng(seed).standard_normal(m)*np.exp(-np.linspace(0,6,m)); ir/=np.sqrt((ir**2).sum())
    y=fftconvolve(np.concatenate([x[-m:],x]), ir)[m:m+len(x)]; return x*(1-wet)+y*wet*2.5
def lp(x,f,o=2): b,a=butter(o,f/(SR/2)); return lfilter(b,a,x)
def hp(x,f,o=2): b,a=butter(o,f/(SR/2),'high'); return lfilter(b,a,x)
def bp(x,lo,hi): b,a=butter(2,[lo/(SR/2),hi/(SR/2)],'band'); return lfilter(b,a,x)
def save(name, st, peak=0.55):
    st=st/np.max(np.abs(st))*peak
    os.makedirs('loops',exist_ok=True)
    pcm=(st*32767).astype(np.int16).tobytes()
    subprocess.run(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(SR),"-ac","2","-i","-","-c:a","aac","-b:a","112k",f"loops/{name}.m4a"],input=pcm,check=True)
    subprocess.run(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(SR),"-ac","2","-i","-","-t","30","-c:a","libmp3lame","-b:a","192k",f"Music_{name}.mp3"],input=pcm,check=True)

# ---------- 1. Lo-fi study beat: 72 bpm, 18 bars, chords Am7 | Fmaj7 | G6 (2 bars each)
def epiano(freq, dur):
    n=int(dur*SR); t=np.arange(n)/SR
    x=np.sin(2*np.pi*freq*t)+0.3*np.sin(2*np.pi*2*freq*t)*np.exp(-t*3)+0.12*np.sin(2*np.pi*3*freq*t)*np.exp(-t*5)
    return x*env_adsr(n,0.008,0.6,0.35,0.4)*(1+0.12*np.sin(2*np.pi*4.5*t))
def lofi():
    beat=60/72; bar=4*beat
    keys=np.zeros(N); bass=np.zeros(N); drums=np.zeros(N)
    chords=[[57,60,64,67],[53,57,60,64],[55,59,62,64]]
    roots=[45,41,43]
    for b in range(18):
        ci=(b//2)%3; t0=b*bar
        for k,m in enumerate(chords[ci]):
            place(keys, epiano(midi(m+12), bar*0.95)*0.22, t0+0.012*k)
        if b%2==1:  # small melodic answer
            for j,m in enumerate([chords[ci][3]+12, chords[ci][2]+12]):
                place(keys, epiano(midi(m), beat*1.2)*0.12, t0+2*beat+j*beat*0.75)
        n=int(bar*SR); tt=np.arange(n)/SR
        place(bass, np.sin(2*np.pi*midi(roots[ci])*tt)*env_adsr(n,0.02,0.5,0.7,0.3)*0.5, t0)
        for q in range(4):
            tq=t0+q*beat
            if q in (0,2) or (q==3 and b%2): # kick
                n=int(0.35*SR); tt=np.arange(n)/SR
                f=50+40*np.exp(-tt*30); place(drums, np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-tt*9)*0.9, tq+(beat/2 if q==3 else 0))
            if q in (1,3): # snare
                n=int(0.25*SR); nz=bp(rng.standard_normal(n),900,5000)*np.exp(-np.arange(n)/SR*18)
                place(drums, nz*0.35, tq)
            for e in range(2): # swung hats
                n=int(0.05*SR); nz=hp(rng.standard_normal(n),7000)*np.exp(-np.arange(n)/SR*80)
                place(drums, nz*(0.12 if e==0 else 0.07), tq+e*beat*0.58)
    crackle=np.zeros(N); idx=rng.integers(0,N,900); crackle[idx]=rng.uniform(-1,1,900); crackle=hp(crackle,2000)*0.15
    mix=circ_reverb(keys,2.2,0.3)+lp(bass,400)+drums
    mix=lp(mix,6500)+crackle+lp(rng.standard_normal(N),900)*0.01
    w=0.12*np.sin(2*np.pi*np.arange(N)/N*6)  # slight stereo movement
    return np.stack([mix*(1-w)+keys*0.04, mix*(1+w)-keys*0.04],1)

# ---------- 2. Calm piano: 60 bpm, 15 bars; C | G/B | Am | F | G (3 bars each), eighth-note arpeggios
def piano(freq, dur=3.0):
    n=int(dur*SR); t=np.arange(n)/SR; x=np.zeros(n)
    for k,(a,dec) in enumerate([(1,1.2),(0.5,1.8),(0.25,2.5),(0.15,3.2),(0.08,4)]):
        f=freq*(k+1)*(1+0.0004*k*k); x+=a*np.sin(2*np.pi*f*t)*np.exp(-t*dec)
    a=int(0.004*SR); x[:a]*=np.linspace(0,1,a); return x
def calm_piano():
    beat=1.0; bar=4*beat; buf=np.zeros(N); pad=np.zeros(N)
    prog=[[48,55,60,64,67],[47,55,59,62,67],[45,52,57,60,64],[41,53,57,60,65],[43,55,59,62,67]]
    pattern=[0,2,3,4,3,2,1,2]
    for b in range(15):
        ch=prog[(b//3)%5]
        place(buf, piano(midi(ch[0]),4)*0.45, b*bar)
        for i,p in enumerate(pattern):
            place(buf, piano(midi(ch[p]+12),2.2)*0.22*(0.9+0.2*rng.random()), b*bar+i*beat/2)
        if b%3==2:
            place(buf, piano(midi(ch[4]+24),3)*0.12, b*bar+2.5*beat)
        n=int(bar*SR); tt=np.arange(n)/SR
        for m in ch[1:4]:
            place(pad, np.sin(2*np.pi*midi(m)*tt)*env_adsr(n,1.2,0.5,0.8,1.2)*0.05, b*bar)
    mix=circ_reverb(buf,3.0,0.35)+circ_reverb(pad,3.5,0.5,5)
    return np.stack([mix, np.roll(mix,int(0.012*SR))],1)

# ---------- 3. Morning flute, raag Bhupali (S R G P D) over a tanpura drone, Sa = D (146.8 Hz)
SA=50  # D3 midi
def tanpura():
    buf=np.zeros(N); cyc=4.0  # P S S S, every 4 s -> 15 cycles
    for c in range(15):
        for j,m in enumerate([SA+7-12+12, SA+12, SA+12, SA]):
            n=int(3.5*SR); t=np.arange(n)/SR; f=midi(m); x=np.zeros(n)
            for k in range(1,12):
                x+=(1/k)*np.sin(2*np.pi*f*k*t+0.3*np.sin(2*np.pi*0.7*t))*(0.6+0.4*np.sin(2*np.pi*(0.15+k*0.03)*t))
            place(buf, x*np.exp(-t*0.6)*0.25, c*cyc+j*1.0)
    return buf
def flute_note(m, dur, glide_from=None):
    n=int(dur*SR); t=np.arange(n)/SR
    f1=midi(m); f0=midi(glide_from) if glide_from else f1
    g=np.minimum(1,t/0.18); f=f0+(f1-f0)*g
    f=f*(1+0.006*np.sin(2*np.pi*5.2*t)*np.minimum(1,t/0.4))
    ph=2*np.pi*np.cumsum(f)/SR
    x=np.sin(ph)+0.18*np.sin(2*ph)+0.06*np.sin(3*ph)
    breath=bp(rng.standard_normal(n),1500,6000)*0.05
    e=env_adsr(n,0.12,0.3,0.85,0.35)
    return (x+breath)*e
def flute():
    S=SA+12; scale={'S':0,'R':2,'G':4,'P':7,'D':9,"S'":12,'d':-3,'p':-5}
    phrases=[ [('S',1.5),('R',1),('G',2),('R',1),('S',2)],
              [('G',1),('P',1.5),('D',1),('P',1),('G',2.5)],
              [('P',1),('D',1),("S'",2.5),('D',1),('P',1.5),('G',2)],
              [('G',1),('R',1),('S',1.5),('d',1),('S',3)] ]
    buf=np.zeros(N); t=1.0; prev=None; i=0
    while t<56:
        for nm,d in phrases[i%4]:
            m=S+scale[nm]; buf_sig=flute_note(m, d+0.25, prev if prev and abs(prev-m)<=4 else None)
            place(buf, buf_sig*0.35, t); t+=d; prev=m
        t+=1.5; i+=1
    mix=circ_reverb(buf,3.2,0.4)+tanpura()*0.55
    return np.stack([mix, np.roll(mix,int(0.009*SR))],1)

save('lofi_study', lofi())
save('calm_piano', calm_piano())
save('morning_flute', flute())
print('done')
