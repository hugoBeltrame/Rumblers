const fs=require('fs');const V=(nom,min,mus,segments)=>fs.writeFileSync(`v_${nom}.json`,JSON.stringify({nom,miniature:min,musique:mus,sortie:`C:/Users/hugo1/Desktop/claude/Rumblers-videos/${nom}.mp4`,segments}));
const carte=(dir,start,len,titre)=>({dir,start,len,beats:6,carte:1,titre,sons:[['KO',0,.8]]});
const m=(a,b,t,c='blanc',s=190,y=1240)=>[a,b,t,c,s,y];
const F2=carte('f2',272,100,'OUT NOW.');
const pov=[[m(0,1.5,'POV:'),m(1.5,3,'THIS GAME')],[m(0,1.5,'HAS NO'),m(1.5,3,'GUNS.','jaune')],[m(0,1.5,'JUST'),m(1.5,3,'FISTS','jaune')],[m(0,1.5,'AND'),m(1.5,3,'KICKS.','jaune')],[m(0,1.5,'AND IT\'S'),m(1.5,3,'FREE.','jaune')]];
const ps=['Heavy','Heavy2','Light','KO','Heavy'];
V('tiktok_6_pov','05',2,[...pov.map((mots,i)=>({dir:'pov',start:i*50,len:50,beats:3,mots,sons:[['KickSwing',14,.6],[ps[i],+process.env.IP||24,1.2]]})),F2]);
const k=+process.env.IK||48;const b=k/16.36;
V('tiktok_8_ralenti','07',3,[{dir:'f6',start:250,len:100,beats:6,mots:[m(0,b,'WAIT FOR IT...','blanc',150),m(b,6,'K.O.','rouge',330)],sons:[['HeavySwing',k-14,.5],['KO',k,1.4],['Heavy2',k,1]]},{dir:'f6',start:350,len:100,beats:6,mots:[m(0,b,'ONE MORE...','blanc',150),m(b,6,'K.O.','rouge',330)],sons:[['Dive',k-22,.6],['Slam',k,1.3],['KO',k,1]]},{...F2,titre:'PLAY NOW.'}]);
// v8 : départ sur un plan normal, puis deux K.O. au ralenti
V('tiktok_8_ralenti','07',3,[{dir:'f2',start:0,len:34,beats:2,mots:[m(0,2,'WAIT FOR IT...','blanc',150)],sons:[['KickSwing',4,.6],['Heavy',13,1]]},
{dir:'f6',start:250,len:100,from:21,beats:4,mots:[m(.8,4,'K.O.','rouge',330)],sons:[['HeavySwing',22,.6],['KO',34,1.4],['Heavy2',34,1]]},
{dir:'f2',start:170,len:34,beats:2,mots:[m(0,2,'ONE MORE...','blanc',150)],sons:[['Dive',2,.6],['Slam',13,1]]},
{dir:'f6',start:350,len:100,from:6,beats:4.5,mots:[m(1.6,4.5,'K.O.','jaune',330)],sons:[['Dive',10,.6],['Slam',32,1.4],['KO',32,1]]},{...F2,titre:'PLAY NOW.'}]);
const noms=[['BOXING RED','COMMON','gris'],['BLUE STEEL','RARE','bleu'],['NEON PINK','RARE','bleu'],['HONEYCOMB','EPIC','violet'],['COBRA','EPIC','violet'],['DRAGON','EPIC','violet'],['SOLID GOLD','LEGENDARY','orange'],['ANGEL','LEGENDARY','orange'],['INFERNO','LEGENDARY','orange'],['SINGULARITY','MYTHIC','rose'],['FALLEN ANGEL','MYTHIC','rose'],['GALAXY','MYTHIC','rose']];
V('tiktok_7_gants','09',1,[...noms.map((n,i)=>({dir:'gants',start:i*17,len:17,beats:1,flash:0,mots:[m(0,1,'PICK YOUR GLOVES','blanc',110,300),m(0,1,n[0],'blanc',130,1400),m(0,1,n[1],n[2],100,1560)],sons:[['Tic',0,.9],...(i>8?[['Light',0,.7]]:[])]})),{...F2,titre:'OUT NOW.'}]);
const F3=carte('f3',272,100,'OUT NOW.');
const mots=[[m(0,1,'NO'),m(1,2,'GUNS.','jaune')],[m(0,1,'NO'),m(1,2,'SWORDS.','jaune')],[m(0,1,'JUST'),m(1,2,'PUNCHES.','jaune')],[m(0,2,'KICKS.','jaune')],[m(0,2,'SLAMS.','jaune')],[m(0,1,'AND'),m(1,2,"IT'S")],[m(0,2,'FREE.','jaune',300)]];
const s5=['KO','Heavy','KO','Heavy2','Slam','Heavy','Heavy2'];
V('tiktok_5_mots','04',4,[...mots.map((x,i)=>({dir:'f3',start:372+i*34,len:34,beats:2,mots:x.map(y=>[y[0],y[1],y[2],y[3],y[4]==300?300:210,960]),sons:[['KickSwing',4,.6],[s5[i],13,1.1]]})),F3]);
// v9 : ce jeu en 15 secondes (tout est filmé d'un coup dans f9, un numéro = une image)
{const Bt=60/110*30,seg=[];let t=0;const S=(beats,o)=>{const a=Math.round(t);t+=beats*Bt;seg.push({dir:'f9',start:a,len:Math.round(t)-a,beats,...o})};
S(2,{mots:[m(0,1,'THIS GAME','blanc',170,420),m(1,2,'IN 15 SECONDS','jaune',150,420)],sons:[['Tic',0,.8],['Tic',16,.8],['HeavySwing',18,.9],['Heavy2',26,1.4]]});
[[['Light',5,1.3]],[['Light2',3,1.2],['Heavy',11,1.2]],[['KickSwing',0,.7],['Heavy',6,1.3]],[['Dive',-4,.6],['Slam',6,1.5]],[['HeavySwing',2,1]],[['Heavy2',6,.9],['Tic',6,1]],[['KickSwing',1,.9]],[['Swing',2,1],['Swing',10,1]]].forEach((sons,i)=>S(1,{sons,...(i==7?{mots:[m(0,1,'WALL RUN','blanc',190,420)]}:{})}));
for(let i=1;i<9;i++)S(.5,{mots:[m(0,1,i+(i>1?' MAPS':' MAP'),'jaune',190,1480)],sons:[['Tic',0,.8]]});
['6','12','18','24','30','36','42','45'].forEach(n=>S(.5,{flash:0,mots:[m(0,1,n+' GLOVES','blanc',170,330)],sons:[['Tic',0,.8],['Light',0,.5]]}));
for(let i=0;i<8;i++)S(.5,{flash:i?0:1,mots:[m(0,1,'RANKED 1V1 & 2V2','blanc',105,215)],sons:[[i%2?'Light2':'Light',3,1.1],...(i==7?[['KO',3,1]]:[])]});
S(6,{carte:1,titre:'OUT NOW.',sons:[['Slam',12,1.3]]});
V('tiktok_9_en_15_secondes','10',0,seg);console.log(Math.round(t),seg.length)}
