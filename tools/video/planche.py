import sys, numpy as np, OpenImageIO as oiio
a=sys.argv[sys.argv.index('--')+1:]; out=a[0]; cols=int(a[1]); w=int(a[2]); fs=a[3:]
ims=[]
for f in fs:
    b=oiio.ImageBuf(f); s=b.spec(); h=round(w*s.height/s.width)
    r=oiio.ImageBufAlgo.resize(b,roi=oiio.ROI(0,w,0,h,0,1,0,3)); ims.append(r.get_pixels(oiio.FLOAT)[...,:3])
h=max(i.shape[0] for i in ims); rows=(len(ims)+cols-1)//cols
g=np.zeros((rows*h,cols*w,3),np.float32)
for k,i in enumerate(ims): y,x=divmod(k,cols); g[y*h:y*h+i.shape[0],x*w:x*w+w]=i
o=oiio.ImageBuf(oiio.ImageSpec(g.shape[1],g.shape[0],3,'uint8')); o.set_pixels(oiio.ROI(),g); o.write(out)
