"""Original procedural mesh builder. Local axes are right, up, forward."""
import numpy as np
from pathlib import Path
import math, json, os, random
from math import sin,cos,pi,sqrt
from collections import defaultdict
V=lambda *v:np.array(v,float)
Y=V(0,1,0);X=V(1,0,0);Z=V(0,0,1)
root=Path(__file__).resolve().parents[2]
out=Path(os.environ.get("NH_BUILD",str(root/'.forge')))
out.mkdir(exist_ok=True,parents=True)
(out/'.gdignore').touch()
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-8)
def lerp(a,b,t):return a+(b-a)*t
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0.,1.)
 return t*t*(3-2*t)
def rgb(code):
 if isinstance(code,str):return np.array(list(bytes.fromhex(code)),float)/255
 return np.array(code,float)
def noise(p):
 q=np.sin(p@V(12.9898,78.233,41.123))*43758.5453
 return q-np.floor(q)
def field(p):
 q=np.floor(p);d=p-q;d=d*d*(3-2*d)
 return sum(noise(q+V(i,j,k))*(d[:,0] if i else 1-d[:,0])*(d[:,1] if j else 1-d[:,1])*(d[:,2] if k else 1-d[:,2]) for i in [0,1] for j in [0,1] for k in [0,1])
def basis(axis):
 f=norm(axis);t=norm(np.cross(f,Y if abs(f[1])<.85 else X))
 return t,np.cross(f,t)
class Mesh:
 def __init__(self):
  self.parts=[]
 def add(self,p,f,c,n=None,uv=(0,0),uv2=(0,0),alpha=1.):
  p=np.asarray(p,dtype=float);f=np.array(f,dtype='i4').reshape(-1,3)
  if n is None:
   a,b,d=p[f].transpose(1,0,2);sur=np.cross(b-a,d-a)
   n=np.zeros_like(p)
   for i in range(3):np.add.at(n,f[:,i],sur)
   n=norm(n)
  arr=np.empty((len(p),14),float)
  arr[:,:3]=p;arr[:,3:6]=n;arr[:,6:9]=rgb(c);arr[:,9]=alpha;arr[:,10:12]=uv;arr[:,12:14]=uv2
  self.parts.append((arr,f))
 def arrays(self):
  p=[];f=[];offset=0
  for a,t in self.parts:
   p.append(a);f.append(t+offset);offset+=len(a)
  return np.vstack(p),np.vstack(f)
 def save(self,name,skin=None):
  a,f=self.arrays()
  a[:,[2,5]]*=-1
  assert np.all(np.isfinite(a)) and f.min()>=0 and f.max()<len(a)
  with open(out/(name+'.nhm'),'wb') as b:
   np.array([len(a),len(f),int(skin!=None)],'<i4').tofile(b)
   a[:,:3].astype('<f4').tofile(b);a[:,3:6].astype('<f4').tofile(b)
   np.clip(a[:,6:10]*255+.5,0,255).astype('u1').tofile(b)
   a[:,10:12].astype('<f4').tofile(b);a[:,12:14].astype('<f4').tofile(b)
   f.astype('<i4').tofile(b)
   if skin is not None:
    skin[0].astype('<i4').tofile(b);skin[1].astype('<f4').tofile(b)
  return len(f)
 def sweep(self,pts,radii,color,sides=8,aux=(0,0),flat=1.,caps=True,up=None):
  pts=np.array(pts,float)
  axis=norm(np.gradient(pts,axis=0))
  radii=np.broadcast_to(radii,(len(pts),))
  if up is None:ref=basis(axis[0])[0]
  else:ref=np.array(up,float)
  p=[];uv=[];n=[];f=[];c=[];dist=0
  for i,t in enumerate(axis):
   b=norm(np.cross(t,ref));ref=np.cross(b,t)
   if i:dist+=np.linalg.norm(pts[i]-pts[i-1])
   for j in range(sides):
    a=j*2*pi/sides
    p.append(pts[i]+radii[i]*(cos(a)*ref+flat*sin(a)*b));uv.append([j/sides,dist])
    n.append(cos(a)*ref+sin(a)*b/flat)
    c.append(rgb(color[i] if isinstance(color,list) and isinstance(color[0],(np.ndarray,str,list)) else color))
    if i:
     k=(i-1)*sides+j;h=(i-1)*sides+(j+1)%sides
     f.extend([(k,h,k+sides),(h,h+sides,k+sides)])
  if caps:
   k=len(p)-sides
   for j in range(1,sides-1):f.extend([(0,j+1,j),(k,k+j,k+j+1)])
  self.add(p,f,c,norm(np.array(n)),uv,aux)
 def ball(self,cent,r,col,N=12,lat=8,aux=(0,0),rot=0.,arr=None):
  p,f=sphere(N,lat)
  a=p*r;n=norm(p/r)
  if rot:
   M=np.array([[1,0,0],[0,cos(rot),sin(rot)],[0,-sin(rot),cos(rot)]])
   a=a@M.T;n=n@M.T
  if arr is not None:a=a@arr.T;n=n@arr.T
  self.add(a+cent,f,col,n,uv2=aux)
def sphere(N,lat):
 p=[];f=[]
 for j in range(lat+1):
  a=(j/lat-.5)*(pi-.0001)
  for i in range(N):
   b=i*2*pi/N
   p.append([math.cos(b)*cos(a),sin(a),sin(b)*cos(a)])
   if j:
    k=(j-1)*N+i;h=(j-1)*N+(i+1)%N
    f.extend([(k,k+N,h),(h,k+N,h+N)])
 return np.array(p),np.array(f)

