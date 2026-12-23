# blender -b --factory-startup --python film2.py -- images|son|film|tout  video.json [debut fin]
import sys, os, json, numpy as np, OpenImageIO as oiio
A=sys.argv[sys.argv.index('--')+1:]; MODE=A[0]
H=os.path.dirname(os.path.abspath(__file__)); V=json.load(open(A[1])); W_,H_=1080,1920; FPS=30; BEAT=60/110*FPS
SONS="C:/Users/hugo1/Desktop/claude/Rumblers-code/sons/"; OUT=f"{H}/s_{V['nom']}"
# segments : {dir,start,len,from,beats, mots:[[temps,texte,mode]], sons:[[son,image,gain]], flash, carte}
seq=[]; t=0.0; cuts=[]
for p in V['segments']:
    a=round(t); t+=p['beats']*BEAT; b=round(t); cuts.append(a)
    for k in range(b-a):
        n=b-a; src=round(k*(p['len']-1)/(n-1)) if p.get('etire') else min(p['len']-1,p.get('from',0)+k)
        seq.append((p,src,k,n,a))
N=len(seq)
def px(f,typ=oiio.UINT8):
    b=oiio.ImageBuf(f); s=b.spec()
    if (s.width,s.height)!=(W_,H_): b=oiio.ImageBufAlgo.resize(b,filtername='triangle',roi=oiio.ROI(0,W_,0,H_,0,1,0,3))
    return b.get_pixels(typ)[...,:3]
def masque(txt,taille):
    import subprocess,hashlib
    f=f"{H}/txt/{hashlib.md5(f'{txt}|{taille}'.encode()).hexdigest()[:12]}.png"; return f
def loadm(txt,taille,y,ech=1.0):
    b=oiio.ImageBuf(masque(txt,taille)); s=b.spec()
    if ech!=1: b=oiio.ImageBufAlgo.resize(b,roi=oiio.ROI(0,round(s.width*ech),0,round(s.height*ech),0,1,0,1))
    m=b.get_pixels(oiio.FLOAT)[...,0]; out=np.zeros((H_,W_),np.float32); h,w=m.shape; x=540-w//2; yy=y-h//2
    x0,y0=max(0,x),max(0,yy); x1,y1=min(W_,x+w),min(H_,yy+h); out[y0:y1,x0:x1]=m[y0-yy:y1-yy,x0-x:x1-x]
    r=np.where(out.any(1))[0]; c=np.where(out.any(0))[0]; r0,r1,c0,c1=r[0],r[-1]+1,c[0],c[-1]+1
    r0,c0=max(0,r0-14),max(0,c0-14); r1,c1=min(H_,r1+18),min(W_,c1+14)
    return (slice(r0,r1),slice(c0,c1)),out[r0:r1,c0:c1]
cache={}
def M(*a):
    if a not in cache: cache[a]=loadm(*a)
    return cache[a]
def contour(m,r=9):
    o=m.copy()
    for dx in range(-r,r+1,3):
        for dy in range(-r,r+1,3):
            if dx*dx+dy*dy<=r*r+2: o=np.maximum(o,np.roll(np.roll(m,dx,1),dy,0))
    return o
def pose(im,txt,taille,y,mode,ech=1.0):
    k=(txt,taille,y,ech); sl,m=M(*k); z=im[sl].astype(np.float32)/255; mm=m[...,None]
    if mode=='inv': z=z*(1-mm)+np.clip((.5-z)*1.9+.5,0,1)*mm
    else:
        kc=k+('c',)
        if kc not in cache: cache[kc]=contour(m)
        o=cache[kc][...,None]; col=np.array({'blanc':(1,1,1),'jaune':(1,.82,.1),'rouge':(1,.18,.2),'gris':(.8,.84,.9),'bleu':(.25,.65,1),'violet':(.72,.35,1),'orange':(1,.55,.1),'rose':(1,.25,.6)}[mode],np.float32); z=z*(1-o); z=z*(1-mm)+col*mm
    im[sl]=(np.clip(z,0,1)*255+.5).astype(np.uint8)
def carte():
    cw,ch=800,450; c=np.zeros((ch+120,cw,3),np.float32)+np.array([.07,.075,.09],np.float32)
    b=oiio.ImageBufAlgo.resize(oiio.ImageBuf(f"C:/Users/hugo1/Downloads/Images_Roblox/Couverture_Roblox_{V.get('miniature','01')}.jpg"),roi=oiio.ROI(0,cw,0,ch,0,1,0,3)); c[:ch]=b.get_pixels(oiio.FLOAT)[...,:3]
    n=oiio.ImageBuf(masque('RUMBLERS',78)).get_pixels(oiio.FLOAT)[...,0]; h,w=n.shape; x=(w-cw)//2; n=n[:,x:x+cw]; y=(h-110)//2; n=n[y:y+110]; c[ch+5:ch+115]+=n[...,None]*(1-c[ch+5:ch+115])
    yy,xx=np.mgrid[0:ch+120,0:cw]; R=34; dx=np.maximum(np.maximum(R-xx,xx-(cw-1-R)),0); dy=np.maximum(np.maximum(R-yy,yy-(ch+119-R)),0)
    return c,np.clip(R-np.hypot(dx,dy)+.5,0,1).astype(np.float32)[...,None]
def ecrire(f,im):
    sp=oiio.ImageSpec(W_,H_,3,'uint8'); sp.attribute('compression','jpeg:95'); o=oiio.ImageOutput.create('x.jpg'); o.open(f,sp); o.write_image(np.ascontiguousarray(im)); o.close()
def images(lo,hi):
    os.makedirs(OUT,exist_ok=True); g=np.arange(256); nuit=(g*.42).astype(np.uint8); f1=(g*.45+.55*255).astype(np.uint8); f2=(g*.8+.2*255).astype(np.uint8); C=None
    for i in range(lo,min(hi,N)):
        p,src,k,n,a=seq[i]; im=px(f"{H}/{p['dir']}/{p['start']+src:04d}.png").copy()
        nb=min(i-round(b*BEAT) if i>=round(b*BEAT) else 99 for b in range(0,int(N/BEAT)+2)); e={0:1.13,1:1.07,2:1.03}.get(nb,1.0)
        if p.get('carte'):
            if C is None: C=carte()
            im=nuit[im]; pose(im,p['titre'],p.get('taille',176),470,'blanc'); q=1-(1-min(1,(k+1)/8))**3; y=int(660+(1-q)*1300)
            if y<H_:
                hh=min(570,H_-y); al=C[1][:hh]; z=im[y:y+hh,140:940]/255.; im[y:y+hh,140:940]=((z*(1-al)+C[0][:hh]*al)*255+.5).astype(np.uint8)
            if k>=16: pose(im,p.get('appel','SEARCH IT ON ROBLOX'),62,1395,'jaune')
        for m in p.get('mots',[]):   # [premier temps, dernier temps, texte, mode, taille, y]
            b=(i-a)/BEAT
            if m[0]<=b+1e-3<m[1]:
                d=(i-a)-round(m[0]*BEAT); ee=e if m[3]=='inv' else {0:1.13,1:1.07,2:1.03}.get(d,1.0)
                pose(im,m[2],m[4],m[5],m[3],ee)
        if i>0 and p.get('flash',1): im=f1[im] if k==0 else f2[im] if k==1 else im
        ecrire(f'{OUT}/{i:04d}.jpg',im)
def son():
    import aud, wave
    sr=44100; n=int(N/FPS*sr); o=int(V.get('musique',0)*4*60/110*sr); m=np.load(H+'/mus.npy'); mix=m[o:o+n].astype(np.float64)*.62
    def lire(f):
        d=aud.Sound(SONS+f).resample(sr,0).data(); return d if d.shape[1]==2 else np.repeat(d,2,1)
    c=lire('coups.ogg'); win=lire('stade_victoire.ogg'); amb=lire('stade_ambiance.ogg')
    B=dict(Swing=(.15,.37),HeavySwing=(1.26,1.62),KickSwing=(1.77,2.07),Dive=(2.22,2.67),Light=(2.82,3.14),Light2=(3.29,3.61),Heavy=(4.7,5.45),Heavy2=(5.6,6.35),Slam=(6.5,8.2),Wall=(10.36,11.46),KO=(11.61,13.21),Tic=(16.5,16.72),Bell=(16.87,18.77))
    def add(s,fr,g):
        if isinstance(s,str): x,y=B[s]; s=c[int(x*sr):int(y*sr)]
        q=int(fr/FPS*sr)
        if q<0: s=s[-q:]; q=0
        s=s[:max(0,n-q)]; mix[q:q+len(s)]+=s*g
    mix+=np.resize(amb,(n,2))*.25
    for p,a in zip(V['segments'],cuts):
        for s,j,g in p.get('sons',[]): add(s,a+j-p.get('from',0),g)
        if p.get('carte'): add('Bell',a,.5); add(win,a,.5)
    e=np.ones(n); f=int(.35*sr); e[-f:]=np.linspace(1,0,f); mix*=e[:,None]; mix*=.2/np.sqrt((mix**2).mean()); mix=np.tanh(mix*1.05)*.94
    w=wave.open(OUT+'.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(sr); w.writeframes((mix*32767).astype('<i2').tobytes()); w.close()
def film():
    import bpy
    s=bpy.context.scene; s.render.fps=FPS; s.render.resolution_x,s.render.resolution_y=W_,H_; s.render.resolution_percentage=100; s.view_settings.view_transform='Standard'
    se=s.sequence_editor_create(); st=se.strips.new_image('v',OUT+'/0000.jpg',1,1)
    for i in range(1,N): st.elements.append(f'{i:04d}.jpg')
    se.strips.new_sound('a',OUT+'.wav',2,1); s.frame_start=1; s.frame_end=N; im=s.render.image_settings
    if hasattr(im,'media_type'): im.media_type='VIDEO'
    im.file_format='FFMPEG'; f=s.render.ffmpeg; f.format='MPEG4'; f.codec='H264'; f.constant_rate_factor='HIGH'; f.ffmpeg_preset='GOOD'; f.audio_codec='AAC'; f.audio_bitrate=192
    s.render.filepath=V['sortie']; s.render.use_file_extension=False; bpy.ops.render.render(animation=True)
if MODE=='textes':
    T=set()
    for p in V['segments']:
        for m in p.get('mots',[]): T.add((m[2],m[4]))
        if p.get('carte'): T|={(p['titre'],p.get('taille',176)),(p.get('appel','SEARCH IT ON ROBLOX'),62),('RUMBLERS',78)}
    os.makedirs(H+'/txt',exist_ok=True); open(A[1]+'.txt','w',encoding='utf8').write('\n'.join(f"{masque(*x)}|{x[1]}|{x[0]}" for x in T if not os.path.exists(masque(*x))))
elif MODE=='images': images(int(A[2]),int(A[3]))
elif MODE=='son': son()
else: film()
print('FAIT',MODE,V['nom'],N,round(N/FPS,1),cuts)
