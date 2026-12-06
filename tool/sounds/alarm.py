import numpy as np, subprocess
SR=44100
def save(name, mono, peak=0.7):
    st=np.stack([mono,mono],1); st=st/np.max(np.abs(st))*peak
    subprocess.run(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(SR),"-ac","2","-i","-","-c:a","aac","-b:a","96k",name],
                   input=(st*32767).astype(np.int16).tobytes(),check=True)
# alarm: 2 s loop of rising triple beeps (880-1320 Hz)
n=2*SR; t=np.arange(n)/SR; x=np.zeros(n)
for i,f in enumerate([880,1100,1320]):
    s=int((0.1+i*0.28)*SR); L=int(0.2*SR); tt=np.arange(L)/SR
    env=np.minimum(1,np.minimum(tt/0.01,(0.2-tt)/0.02))
    x[s:s+L]+=env*(np.sign(np.sin(2*np.pi*f*tt))*0.5+np.sin(2*np.pi*f*tt)*0.5)
save('loops/alarm_loop.m4a', x, 0.8)
# soft chime for kids: bell partials, 2.5 s loop
n=int(2.5*SR); t=np.arange(n)/SR; y=np.zeros(n)
for k,(f,a) in enumerate([(784,1),(1568,0.4),(2352,0.2),(1046,0.6)]):
    st=0.0 if k<3 else 0.6
    m=t>=st; tt=t[m]-st
    y[m]+=a*np.sin(2*np.pi*f*tt)*np.exp(-tt*2.2)
save('loops/chime_loop.m4a', y, 0.6)
