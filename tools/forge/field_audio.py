"""Original sound design for Still Lake. Render at 44.1 kHz. No external samples."""
from pathlib import Path
import numpy as np
from scipy import signal
from scipy.io.wavfile import write
from scipy.interpolate import PchipInterpolator
import subprocess
R=44100
rng=np.random.default_rng(744226)
U=rng.uniform
out=Path.cwd()/'legacy_audio_09'
out.mkdir(exist_ok=True)
def grid(s):return np.arange(int(s*R))/R
def tone(t,freq):return np.sin(2*np.pi*np.cumsum(np.broadcast_to(freq,t.shape))/R)
def filter_(x,a,b,order=2):
 return signal.sosfilt(signal.butter(order,[a,b],btype='bandpass',fs=R,output='sos'),x,axis=0)
def band(t,a,b):
 a=filter_(rng.normal(size=t.size),a,b)
 return a/max(.00001,a.std())
def walk(t,rate):
 u=np.arange(0,t[-1]+2./rate,1./rate)
 return PchipInterpolator(u,U(-1,1,len(u)))(t)
def curve(t,x):return PchipInterpolator(np.linspace(0,t[-1],len(x)),x)(t)
def atk(t,start,d,edge=.002):
 a=np.maximum(0,t-start)
 return (1.-np.exp(-a/edge))*np.exp(-a/d)
def win(t,at,width):return np.exp(-((t-at)/width)**2)
def ramp(t,d,e):
 return np.sin(np.minimum(1,t/d)*np.pi/2)**2*np.sin(np.minimum(1,(t[-1]-t)/e)*np.pi/2)**2
def add(x,a,at,f=1):
 i=int(at*R)
 if i>=len(x):return
 n=min(len(x)-i,len(a));x[i:i+n]+=a[:n]*f
def room(x,seconds,level,air=4600,predelay=.015):
 t=grid(seconds)
 ir=band(t,137,air)*np.exp(-t*5.45/seconds)*np.minimum(1,np.maximum(0,t-predelay)*220)
 for delay in [.024,.038,.071,.105,.127]:
  ir[int((delay+predelay)*R)]+=U(-14,14)
 ir/=np.linalg.norm(ir)
 return np.pad(x,(0,len(ir)-1))+signal.fftconvolve(x,ir)*level
def save(name,x,peak=.72,loop=0,lo=39,hi=15900):
 x=filter_(x,lo,hi)
 if loop:
  n=round(loop*R)
  w=np.linspace(0,np.pi/2,n)
  if x.ndim==2:w=w[:,None]
  x[:n]=np.sin(w)*x[:n]+np.cos(w)*x[-n:]
  x=x[:-n]
 else:
  x[:90]*=np.linspace(0,1,90);x[-800:]*=np.linspace(1,0,800)
 scale=max(np.quantile(np.abs(x),.9997),np.max(np.abs(x))*.51)
 x=np.tanh(.98*x/max(1e-8,scale))
 x=x*peak/np.max(np.abs(x))
 target=out/(name+'.wav')
 write(target,R,np.int16(x*32766))
 if loop:
  subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',str(target),'-c:a','libvorbis','-q:a','5',str(target.with_suffix('.ogg'))],check=True)
  target.unlink()
 print(name,len(x)/R,round(10*np.log10(np.mean(x*x)),1),flush=True)
def grains(t,count,a,b,dmin,dmax,lo,hi,kind=0):
 x=np.zeros_like(t)
 q=grid(dmax*5)
 for j in range(count):
  start=U(a,b);d=U(dmin,dmax)
  n=min(len(q),int(d*5*R))
  dt=q[:n];f=np.exp(U(np.log(lo),np.log(hi)))
  mod=U(-.19,.25)
  phase=6.283185307*dt*f*(1.+mod*np.exp(-dt/(d*2.)))
  src=np.sin(phase)+.42*np.sin(phase*1.939)
  if kind==1:src=rng.standard_normal(n)
  elif kind==2:src+=rng.standard_normal(n)*.75
  env=atk(dt,0,d,.00023)*U(.12,1.05)**2
  add(x,src*env,start)
 return x
def wind():
 t=grid(33)
 surge=np.exp(.38*walk(t,.194)+.16*walk(t,.51))
 base=.36*band(t,47,218)*surge
 ch=[]
 for i in range(2):
  air=band(t,179,650)*.169+band(t,616,1820)*.05
  crown=band(t,1680,4850)*(.035+.021*walk(t,2.4))+.012*band(t,5400,9100)
  rush=(.69+walk(t,.32)*.187)*surge
  trees=np.multiply(.054*band(t,780,979)+.039*band(t,319,405),np.maximum(0,walk(t,.18)))
  ch.append(base+(.13*band(t,74,294)+air+crown+trees)*rush)
 save("wind",np.stack(ch,1),.61,4)
 t=grid(26);pre=band(t,180,570)*.11;ch=[]
 for s in [0,1]:
  y=np.zeros_like(t)
  for i in range(22):
   at=i*1.21+U(-.28,.45)
   y+=U(.3,.96)*(win(t,at,U(.28,.62))+.32*win(t,at+.39,.51))
  wash=.27*band(t,116,350)+.25*band(t,360,1140)+.173*band(t,960,2700)+.12*band(t,2260,7200)
  bubbles=grains(t,5300,0,t[-1],.001,.013,388,5328)
  ch.append((.19+y)*(wash+.341*bubbles)+pre)
 save('lake',np.stack(ch,1),.71,3)
 t=grid(18);base=band(t,54,211)*(.122+.044*walk(t,1.6));ch=[]
 for j in range(2):
  x=base+.05*band(t,115,456)+.024*band(t,1200,7600)*(.83+walk(t,3.8)*.46)
  x+=grains(t,2300,0,t[-1],.0004,.007,765,6750,2)*.27
  for i in range(90):
   at=U(0,17.92);p=grid(.10)
   f=U(319,3237)
   flame=(tone(p,f*(1+np.exp(-p/.0025)*2.1))+.81*band(p,1306,11140))*atk(p,.0001,U(.0016,.009),.00019)
   add(x,flame,at,U(.11,.92))
   add(x,flame,at+U(.012,.097),U(.04,.31))
  ch.append(x)
 save("flames",np.stack(ch,1),.78,2)
 t=grid(23);ch=[];bottom=band(t,42,123)
 for j in range(2):
  v=(bottom*.25+band(t,201,313)*.053+band(t,430,899)*.031)*(.71+.23*walk(t,.19))
  for at in [1.73,6.1,6.31,13.18,19.21]:
   p=grid(.158)
   splash=grains(p,22,0,.026,.004,.014,1165,5331)*.52+atk(p,0,.014)*tone(p,525+4600*p)
   add(v,room(splash,1.55,.61,2610),at+U(0,.01),U(.36,.79))
  ch.append(v)
 save("hollow",np.stack(ch,1),.61,3)
def footsteps():
 for k in range(12):
  t=grid(.48);stone=k>=8
  a=U(.073,.135)
  heel=atk(t,.012,.044,.004);toe=atk(t,a,.072,.022)
  body=(band(t,47,145)+.63*band(t,144,357))*(heel+toe*.59)
  cloth=(band(t,432,1200)*.083+.072*band(t,1650,6351))*win(t,a+.073,.081)
  if not stone:
   # A dry crust breaks in two stages as the boot transfers weight onto its toe.
   x=grains(t,945,.006,.254,.00035,.0044,760,6800,2)
   crunch=(.28*band(t,228,963)+.21*band(t,892,3021)+.094*band(t,3200,9923)+x*.46)
   squeeze=band(t,997,1431)*.096*win(t,a+.02,U(.018,.056))
   y=.92*body+cloth+crunch*(heel+toe*1.21+.21*win(t,a,.065))+squeeze
  else:
   x=.47*band(t,510,2265)+.32*band(t,1527,7910)
   y=body+cloth+x*(atk(t,.01,.017)+.6*atk(t,.075,.025))+.18*grains(t,24,.061,.282,.001,.012,1641,5721)
  save(('stonefoot' if stone else 'step')+str(k%8),room(y,.182,.056),.61)
def impact(t,base,stone=False):
 at=U(.012,.026)
 x=band(t,635,7401)*atk(t,at,.009,.0005)+band(t,111,559)*atk(t,at,.045)
 x+=band(t,58,162)*atk(t,at+.004,.059)*.64
 for i in range(11):
  freq=base*U(1.,5.)
  d=U(.018,.134)*(1.-freq/8651.)
  x+=tone(t,freq)*atk(t,at,d,.0006)*U(.1,.45)*(1. if stone else .71)
 x+=grains(t,45,at+.004,at+.12,.001,.008,805,7237,2)*.48
 return x
def actions():
 for i in range(4):
  t=grid(.5)
  x=impact(t,U(85,171))+.88*band(t,550,2370)*atk(t,.038,.021)
  x+=.68*grains(t,31,.026,.16,.0008,.009,330,2003,1)
  save('chop'+str(i),room(x,.61,.09,2650,.038),.85)
  x=impact(t,U(512,1190),True)+.55*grains(t,42,.066,.32,.001,.017,2146,5107)
  save('stone'+str(i),room(x,.49,.088),.76)
  t=grid(.35);v=win(t,.171,.063)
  save('swing'+str(i),v*(band(t,91,352)*.7+band(t,199,816)*.36+band(t,1312,4205)*.084)+.048*band(t,3200,7210)*win(t,.047,.044),.67)
 for i in range(2):
  t=grid(2.48);x=grains(t,260,.03,.87,.0009,.016,168,4230,2)*(.43+win(t,.061,.08))
  x+=.73*band(t,95,680)*win(t,.44,.36)
  x+=.63*band(t,537,2067)*win(t,.69,.32)
  x+=2.9*band(t,43,187)*atk(t,.921,.21,.012)+1.4*band(t,132,1086)*atk(t,.925,.218)
  x+=.66*grains(t,392,.866,1.63,.0006,.023,175,2707,2)
  save('snap'+str(i),room(x,.72,.135,2011,.067),.88)
 t=grid(.38)
 x=band(t,231,1231)*atk(t,.009,.018)+.7*band(t,1736,6486)*atk(t,.018,.012)
 save("ui",x+.072*band(t,2300,7310)*win(t,.063,.029),.43)
 t=grid(.83)
 x=grains(t,86,.006,.133,.0007,.008,1555,8427,2)+.39*band(t,2461,8617)*win(t,.087,.046)
 x+=band(t,120,1645)*atk(t,.156,.159,.036)+.21*band(t,1457,7150)*atk(t,.127,.114)
 save("match",x,.82)
 x=np.zeros_like(t)
 for at in [.03,.183,.264]:add(x,impact(grid(.32),U(97,231)),at,.6)
 save("wood",x,.7)
 x*=.43;add(x,impact(grid(.45),387,True),.329,.38)
 save("craft",x+.13*band(t,910,3409)*win(t,.373,.172),.69)
 save("bow",room((tone(t,119+92*np.exp(-t*38))+.46*tone(t,288+131*np.exp(-t*44)))*atk(t,.01,.053)+.7*band(t,336,3184)*atk(t,.018,.049)+.31*band(t,1104,6323)*win(t,.14,.08),.42,.061),.81)
 save('hit',band(t,53,331)*atk(t,.024,.073)+.75*band(t,611,3895)*atk(t,.012,.029)+.3*grains(t,64,.026,.119,.0002,.004,690,5104,2),.78)
 save("lit",(.41*band(t,75,260)+.22*band(t,321,1245)+.08*band(t,2507,6105))*atk(t,.002,.205,.048)+.06*grains(t,76,.092,.66,.0007,.006,1394,6010,2),.63)
 t=grid(1.59)
 x=grains(t,637,.06,1.322,.001,.006,1447,8146,2)
 save("cook",(.24*x+.14*band(t,1714,8190))*ramp(t,.18,.51),.64)
 x=np.zeros_like(t)
 for at in [.01,.43,.813]:
  x+=.77*band(t,83,320)*atk(t,at,.061,.021)+grains(t,145,at,at+.096,.001,.006,552,3188,2)*.37
 save('eat',x,.57)
 x=grains(t,670,.01,.882,.001,.012,423,2395)*ramp(t,.12,.43)*.3
 for at in [.075,.411,.791]:x+=(band(t,150,438)+band(t,566,934)*.43)*win(t,at,.053)
 save('drink',x+.19*band(t,518,2607)*win(t,.474,.38),.62)
 save('death',room((.73*band(t,50,154)+.18*band(t,480,3280))*win(t,.296,.278)+.3*band(t,71,301)*atk(t,.62,.34),1.2,.155),.71)

def voice(t,pitches,amps,formants,grain,air=.1,wobble=.017):
 f=curve(t,pitches)*(1.+walk(t,13)*wobble+walk(t,86)*grain*.13+walk(t,5)*grain*.066)
 amp=curve(t,amps)*ramp(t,.053,.138)
 # Voiced excitation with irregular subharmonics and changing glottal pressure.
 phase=np.cumsum(f/R)
 pulses=np.maximum(np.sin(phase*2*np.pi),0)**3
 rough=band(t,61,1957)
 pulses*=1.+grain*(np.sin(phase*math_pi*.997)*.68+.54*rough+.26*np.sin(phase*math_pi*.667))
 pulses+=.14*grain*band(t,223,1059)+.081*air*band(t,567,3711)
 pulses=filter_(pulses,51,7265,1)
 base=.38*tone(t,f)+.91*pulses
 for a,b,w in formants:base+=w*filter_(pulses,a,b,1)
 base+=air*(band(t,317,1731)+.26*band(t,1207,4820))
 return base*amp*(.92+.113*walk(t,26)+.081*walk(t,6))
math_pi=np.pi
def fauna():
 for i in range(3):
  t=grid(U(3.82,5.1));scale=U(.79,1.015)
  pitch=np.array([182,251,349,395,406,416,404,392,398,381,372,346,322,253,202])*scale
  a=voice(t,pitch,[0,.44,.86,.93,.8,.68,.76,.53,.42,.27,.12,0],[(367,587,1.),(794,1183,.57),(1444,2020,.34)],.104,.013,.012)
  x=np.zeros(len(t)+R*2)
  add(x,a,.018)
  for delay,gain in [(.15,.16),(.28,.11),(.406,.087),(.668,.048)]:add(x,filter_(a,217,1801),delay+U(-.019,.022),gain)
  if i!=1:
   b=voice(t*.99,pitch*1.22,[0,.45,.82,.64,.74,.45,.24,.31,0],[(435,735,.94),(904,1460,.77)],.083,.022,.021)
   add(x,b,1.25,.285)
  save("howl"+str(i),room(x,1.32,.154,1654,.087),.78,hi=4100)
  t=grid(U(1.43,2.38))
  v=voice(t,[69,81,68,76,80,54,69,57,51],[0,.54,.88,.59,.78,.9,.42,0],[(102,242,1.6),(413,628,.89),(1110,1740,.77)],.94,.08,.04)
  save("growl"+str(i),room(v,.39,.057),.73,hi=4563)
  t=grid(U(1.92,2.83))
  a=voice(t,[54,71,86,121,119,108,116,94,83,72,48],[0,.42,.76,.98,.85,.77,.71,.83,.54,.22,0],[(149,376,1.62),(468,714,1.17),(932,1505,1.11)],1.27,.18,.061)
  a+=.43*voice(t,[52,79,67,84,67,46],[0,.61,.97,.49,0],[(90,242,1.4)],.92,.17,.13)
  save("roar"+str(i),room(a,1.01,.102,2760,.043),.88,hi=5930)
  for name in ['bite','swipe','yelp','snort','call']:
   t=grid({"yelp":.87,"snort":1.28,"call":2.42}.get(name,.68))
   if name=='call':
    y=voice(t,[77,141,175,218,198,150,108,77],[0,.42,.91,.85,.62,.64,.24,0],[(279,459,1.1),(621,954,1.08)],.46,.057)
   elif name=='snort':y=(band(t,245,556)*.47+band(t,914,2404)*.26)*win(t,.32,.196)*(.84+.21*walk(t,43))
   elif name=='yelp':y=voice(t,[233,562,652,420,187],[0,.91,.51,.19,0],[(460,871,.89),(1122,1783,.77)],.376,.123)
   else:
    y=voice(t,[87,145,112,71,59],[0,1,.71,.5,0],[(136,385,1.04),(667,1440,.83)],.921,.12)
    y+=band(t,134,637)*atk(t,.183,.072)*2+band(t,1217,3360)*atk(t,.179,.044)
   save(name+str(i),room(y,.81 if name=='call' else .42,.094,3201),.69)
  t=grid(1.69);x=np.zeros_like(t)
  for at in [.03,.68]:
   p=grid(U(.33,.51))
   y=voice(p,[343,549,515,427,369],[0,.91,.72,.74,.02],[(723,1234,1.38),(1540,2450,1.06)],.64,.073)
   add(x,y,at,U(.51,.81))
  save("raven"+str(i),room(x,1.1,.14,2632),.6)
  x=grains(t,189,.151,.93,.002,.013,237,1354,2)*.377+band(t,91,647)*win(t,.48,.32)
  save("bough"+str(i),room(x,.84,.079,2724),.6)
  x=band(t,303,1653)*win(t,.47,.303)+.27*band(t,1200,4370)*win(t,.333,.307)
  save("breath"+str(i),x,.45)
if __name__=="__main__":
 wind()
 footsteps()
 actions()
 fauna()

