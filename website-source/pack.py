from PIL import Image;import numpy as np,json,re,os,glob
from concurrent.futures import ThreadPoolExecutor as T
W=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','website','');os.makedirs(W+'mac',exist_ok=True)
def f(a):
    src,dst,n=a;im=np.asarray(Image.open(src).convert('RGBA')).astype(float);h=im.shape[0]
    al=im[...,3]/255;m=np.clip(np.minimum.reduce([np.arange(h)[:,None]*np.ones(h),np.arange(h)[::-1][:,None]*np.ones(h),np.arange(h)[None]*np.ones((h,1)),np.arange(h)[::-1][None]*np.ones((h,1))])/(h*.09),0,1)
    soft=np.clip((al-.10)/.90,0,1);al=np.where(al>.97,al,soft*m);rng=np.random.default_rng(3);im[...,3]=np.clip(al*255+np.where((al>.004)&(al<.9),rng.uniform(-1.2,1.2,al.shape),0),0,255)
    Image.fromarray(im.astype('uint8')).save(dst,quality=78,alpha_quality=100,method=4)
jobs=[(p,W+'mac/f%s.webp'%re.search(r'f(\d+)',os.path.basename(p))[1],0) for p in glob.glob('fr/*.png')]+[(p,W+'mac/b%s.webp'%re.search(r'f(\d+)',os.path.basename(p))[1],0) for p in glob.glob('hi/*.png')]
list(T(6).map(f,jobs));print(len(jobs))
a=Image.new('RGB',(4480,2520))
for i in range(49):a.paste(Image.open(f'rk/r{i:02d}.png').convert('RGB'),(i%7*640,i//7*360))
a.save(W+'film.webp',quality=74);Image.open('t/wall.png').convert('RGB').save(W+'wall.webp',quality=84)
s=open(W+'main.js').read();s=re.sub(r'/\*Q\*/.*?/\*Q\*/',lambda _:'/*Q*/'+open('fr/quads.json').read()+'/*Q*/',s,flags=re.S);open(W+'main.js','w').write(s)
