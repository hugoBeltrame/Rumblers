import sys,os,numpy as np,OpenImageIO as o
a=sys.argv[sys.argv.index('--')+1:];n=int(a[1]);W=int(os.environ.get('L','250'));I=[]
for f in a[2:]:
    b=o.ImageBuf(f);s=b.spec();h=round(W*s.height/s.width);I.append(o.ImageBufAlgo.resize(b,roi=o.ROI(0,W,0,h,0,1,0,3)).get_pixels(o.UINT8)[...,:3])
h=max(i.shape[0] for i in I);r=(len(I)+n-1)//n;c=np.zeros((r*h,n*W,3),np.uint8)
for k,i in enumerate(I): c[k//n*h:k//n*h+i.shape[0],k%n*W:k%n*W+W]=i
sp=o.ImageSpec(n*W,r*h,3,'uint8');q=o.ImageOutput.create('x.jpg');q.open(a[0],sp);q.write_image(c);q.close();print('OK',c.shape)
