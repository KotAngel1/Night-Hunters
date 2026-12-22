"""Original score: 'Свет за елями'. Render the melody, pedal tones and room tail together as one cyclic piece."""
import numpy as np,subprocess
from scipy import signal
from scipy.io import wavfile
from pathlib import Path
rng=np.random.default_rng(8731)
R=32000
T=60/64
N=round(R*T*80*4)
H=np.zeros((N,2),np.float32)
pi=np.pi
def hz(m):return 440*2**((m-69)/12)
def taper(t,w):return np.sin(np.minimum(np.maximum(t/w,0),1)*(np.pi/2))**2
def shape(x,f,btype='lowpass',n=2):
 return signal.sosfilt(signal.butter(n,f,fs=R,btype=btype,output='sos'),x,axis=0).astype('f')
def note_out(x,at,level,pan):
 pan=np.clip(pan,-.87,.87)
 at=int(at*R)%N
 q=min(len(x),N-at)
 for i in range(2):
  gain=np.sqrt(.5*(1+pan*(2*i-1)))*level
  H[at:at+q,i]+=x[:q]*gain
  if q<len(x):H[:len(x)-q,i]+=x[q:]*gain
def key(at,m,level=1.,length=3.6,bell=False):
 f=hz(m)
 attack=.01+rng.uniform(.001,.01) if not bell else .025
 t=np.arange(int(R*(length+1.6)),dtype='f')/R
 phase=2*pi*f*t
 decay=(.78+1.85*(190/f)**.48)*(1.55 if bell else 1)
 # Two nearly unison strings with a soft hammer and a short soundboard response.
 envelope=taper(t,attack)*np.exp(-t/decay)*np.exp(-np.maximum(t-length,0)*4.2)
 tone=np.zeros_like(t)
 partials=[1.,.51,.22,.11,.073,.052,.021,.012] if not bell else [1,.15,.41,.054,.03,.021]
 for j,v in enumerate(partials,1):
  stretch=j*np.sqrt(1+.000084*j*j*(f/300)**.42) if not bell else [1.,2.,3.02,4.14,5.5,6.65][j-1]
  if stretch*f>7000:continue
  start=rng.normal(0,.35)
  tone+=np.sin(phase*stretch+start)*v*np.exp(-(j-1)*t*.52)
  if j<=3:tone+=np.sin(phase*stretch*1.00121+start+.08)*v*.42*np.exp(-(j-.64)*t*.48)
 if not bell:
  thump=shape(rng.normal(0.,1.,len(t)).astype('f'),[100,1600],'bandpass')
  tone+=thump*.24*np.exp(-t*40)+np.sin(t*2*pi*109.3)*.035*np.exp(-t*17)
 vol=level*rng.uniform(.86,1.05)*(.78 if m>67 else 1.)*(.44 if bell else .53)
 note_out(tone*envelope,at,vol,((m-56)/74)+rng.uniform(-.13,.14)+(-.48 if bell else 0))
def bow(at,m,dur,gain,pan):
 # Restrained ensemble, slow changes of bow pressure and tuning.
 f=hz(m)
 t=np.arange(int(R*dur),dtype='f')/R
 a=rng.uniform(1.25,2.38)
 env=taper(t,a)*taper(dur-t,min(dur*.46,rng.uniform(1.65,3.8)))
 env*=1+.105*np.sin(2*pi*t*.45+rng.uniform(-pi,pi))+.08*np.cos(2*pi*t*.16)
 for i in range(2):
  pitch=f*(1+(i-.5)*.0034+rng.normal()*.00033)
  phase=2*pi*(pitch*t+.0015*f*np.sin(1.13*t+rng.uniform(0,5))+.0037*np.sin(t*rng.uniform(23,31)))
  timbre=np.zeros_like(t)
  for j,weight in enumerate([1.,.56,.40,.23,.118,.074,.066,.049,.028,.019,.011,.008],1):
   if j*f>3520:break
   mod=1.+.14*np.sin(t*rng.uniform(.5,2.)+rng.uniform(0,pi*2))
   timbre+=np.sin(j*phase+rng.uniform(0,pi*2))*weight*mod
  hiss=shape(rng.normal(0,1,len(t)).astype('f'),[450,2950],'bandpass')
  note_out((timbre+.023*hiss)*env,at+rng.uniform(-.12,.13),gain*.21,pan+(i-.5)*.64)
# D minor / suspended seconds. A return to D over open fifths at the end of the fifth passage.
C={'d':[38,45,50,53,57,62,64,69],'b':[34,41,50,53,57,62,65,69],
 'f':[41,48,53,57,60,65,67,72],'c':[36,43,48,52,55,62,64,67],
 'g':[31,43,50,55,58,62,65,70],'a':[33,40,48,52,57,60,64,69],
 'e':[40,48,52,55,60,62,67,72],'s':[33,40,50,52,57,62,64,69],
 'u':[38,45,50,55,57,62,64,69]}
progressions=['dbfcgbud','gbfcdeg s'.replace(' ',''),'dbgau bd s'.replace(' ',''),'fbcegbds','dbucgbud']
# Melody is through-composed in eight-beat phrases. Empty spaces leave room for the forest.
themes=[
 [[(.38,69),(2.05,65),(3.06,64),(5.4,62)],[(1.55,57),(3.02,60),(4.1,62)],[(.08,60),(1.6,65),(3.1,67),(6.1,65)],[(1.1,64),(2.7,62),(4.3,55)],[],[(2.15,65),(4.1,69),(5.72,65)],[(1.1,64),(3.1,62),(5.,57)],[(1.32,53),(4.46,57)]],
 [[(.2,58),(1.6,62),(4.2,69),(5.72,67)],[(1,65),(2.44,62),(4.,57)],[(0,60),(1.62,65),(4.15,69),(5.9,72)],[(.42,67),(2.8,64)],[(2.05,62),(3.1,64),(4.2,65),(5.6,69)],[(1.9,67),(5.1,64)],[(2.,62),(4.07,58)],[(1.6,57),(5.8,64)]],
 [[(.24,65),(3.85,62)],[],[(2.2,55),(6.2,62)],[(1.75,60),(5.,57)],[],[(.6,53),(4.,57)],[(2.2,62),(4.7,65)],[(.22,64),(4.2,57)]],
 [[(.36,72),(1.9,69),(3.4,67),(5.,65)],[(.25,62),(1.7,65),(4.,69)],[(1.2,67),(2.95,62),(5.06,64)],[(.06,60),(3.24,55)],[(.55,58),(2.35,62),(5.2,67),(7.,69)],[(1.1,65),(3.,62),(5.18,57)],[(1.55,57),(2.56,62),(4.4,65),(6.75,69)],[(.97,64),(2.5,62),(4.57,57)]],
 [[(1.,57),(3.1,65),(5.12,64)],[(1.6,62),(4.1,57)],[(2.3,55),(5.3,57)],[(3.,52)],[(1.3,58),(3.8,62)],[(1.,57),(2.62,53),(5.18,50)],[(1.35,52),(3.7,50)],[]]]
for s,sequence in enumerate(progressions):
 assert len(sequence)==8
 print('Passage',s,flush=True)
 for j,ch in enumerate(sequence):
  chord=C[ch]
  pos=(8*s+j)*8*T
  dyn=[.72,.88,.62,.94,.68][s]*(.72 if s==4 and j>5 else 1.)
  bow(pos-1.6,chord[0]+(12 if chord[0]<33 else 0),11.1,dyn*.66,-.16)
  if not (s==2 and j in [1,3,4,7]):
   bow(pos-.6,chord[2],rng.uniform(7.7,10.6),.50*dyn,.24)
  if j in [0,2,4,5,7] and s!=2:bow(pos+1.01,chord[4],8.3,.32*dyn,-.22)
  if s in [1,3] and j in [1,2,4,6]:
   bow(pos+2.01,chord[5],6.1,.28*dyn,.34)
  if (s+j)%3 and j<7:key(pos+.018,chord[0],.46*dyn,4.7)
  pattern=[(0,1),(1.07,2),(2.54,4),(4.1,3),(6.05,2)] if s in [1,3] else [(0,2),(1.88,4),(4.05,3)]
  if j==7 or (s,j) in [(2,4),(4,6)]:pattern=[(0,2)]
  for t,k in pattern:
   if s in [0,1,3] or j in [0,3,5,6]:
    key(pos+t*T+rng.uniform(-.05,.05),chord[k],dyn*rng.uniform(.19,.34),rng.uniform(2.0,3.3))
  for i,(t,m) in enumerate(themes[s][j]):
   key(pos+t*T+rng.uniform(-.04,.03),m,dyn*(.91 if i==0 else .70),rng.uniform(2.28,4.47))
  if (s,j) in [(0,2),(1,0),(1,5),(2,2),(3,3),(3,7),(4,1),(4,5)]:
   key(pos+1.6*T,chord[5]+12,.27,5.,True)
   key(pos+4.72*T,chord[4]+12,.21,4.65,True)
def hall(x):
 out=shape(x,48,'highpass')
 for channel in range(2):
  rtime=4.4
  rt=np.arange(int(.48*R),dtype='f')/R
  t=np.arange(int(rtime*R),dtype='f')/R
  ir=shape(rng.normal(0.,1.,len(t)).astype('f'),[122,4600],'bandpass')*np.exp(-1.85*t)*taper(t-.018,.077)
  ir/=np.linalg.norm(ir)
  ir=ir*.32
  for delay,g in [(0.037,.137),(.064,.12),(.102,.097),(.151,.057),(.211,.038)]:
   ir[int(R*delay*rng.uniform(.84,1.1))]+=g
  wet=signal.oaconvolve(H[:,channel]+H[:,1-channel]*.46,ir,mode='full')
  out[:,channel]+=wet[:N]
  out[:len(wet)-N,channel]+=wet[N:]
 return out
out=hall(H)
out*=(.73/np.max(np.abs(out)))
def render():
 path=Path('first_light.ogg')
 subprocess.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(R),'-ac','2','-i','-','-metadata','TITLE=Свет за елями','-metadata','ARTIST=Night Hunters','-metadata','ALBUM=Стылое озеро','-codec:a','libvorbis','-q:a','5',str(path)],input=out.astype('<f').tobytes(),check=True)
 print(path.stat().st_size)
render()
