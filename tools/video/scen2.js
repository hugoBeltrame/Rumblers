// vidéos 10 à 14 (plateau) : un plan par vidéo, les morceaux ne servent qu'aux textes et aux sons
const fs=require('fs');const Bt=60/110*30;
const m=(a,b,t,c='blanc',s=150,y=330)=>[a,b,t,c,s,y];
function video(nom,dir,pas,min,mus,code,cadeau,total,parts,titre='OUT NOW.'){
 const seg=[];let t=0;const der=Math.floor((Math.round(total*Bt)-1)/pas);
 const S=(beats,o)=>{const a=Math.round(t*Bt);t+=beats;const b=Math.round(t*Bt);const s=Math.floor(a/pas),e=Math.min(der,Math.floor((b-1)/pas));seg.push({dir,start:s,len:e-s+1,etire:pas>1?1:0,beats,flash:0,...o})};
 parts(S);
 seg[0].mots=[m(0,9,cadeau,'blanc',105,300),m(0,.5,'USE CODE','blanc',150,430),m(.5,9,code,'jaune',170,430),...(seg[0].mots||[])];
 seg[0].sons=[['Tic',0,.8],['Tic',8,.9],...(seg[0].sons||[])];
 seg.push({dir,start:der,len:1,etire:1,beats:6,carte:1,titre,mots:[m(1.5,6,'CODE: '+code,'blanc',74,1500)],sons:[['KO',0,.8]]});
 fs.writeFileSync(`v_${nom}.json`,JSON.stringify({nom,miniature:min,musique:mus,sortie:`C:/Users/hugo1/Desktop/claude/Rumblers-videos/${nom}.mp4`,segments:seg}));console.log(nom,t+6)}
const F=x=>x*Bt;
// 10 : la tour
video('tiktok_10_la_tour','v10',2,'10',0,'TIKTOK','500 FREE COINS',19,S=>{S(3,{});
 [['BRONZE','orange'],['SILVER','gris'],['GOLD','jaune'],['PLATINUM','bleu'],['DIAMOND','bleu'],['MASTER','violet'],['LEGEND','rouge'],['DIVINE','blanc']].forEach(([n,c],i)=>S(2,{mots:[...(i==0?[m(0,2,'CLIMB THE RANKS','blanc',110,300)]:i==7?[m(0,2,'CAN YOU REACH','blanc',110,300)]:[]),m(0,2,n,c,i==7?230:190,1420)],sons:[['Swing',0,.6],[['Light','Heavy','Light2','Heavy2','Heavy','Light','Heavy2','KO'][i],8,1.2],...(i<7?[['Dive',17,.35],['Tic',27,.6]]:[])]}))});
// 11 : les dominos
{const T=[1.6];for(let k=1;k<=12;k++)T[k]=T[k-1]+.95-.052*(k-1);const cp=['Light','Light2','Heavy','Light','Heavy2','Light2'];
video('tiktok_11_un_coup_de_poing','v11',1,'04',2,'BETAGLOVES','FREE BETA GLOVES',17,S=>{S(3,{});S(14,{flash:1,mots:[m(0,T[0],'1 PUNCH...','blanc',170,330),...T.slice(0,12).map((x,k)=>m(x,T[k+1],'K.O. x'+(k+1),k%2?'jaune':'blanc',190+k*4,330)),m(T[12],T[12]+1.7,'...','blanc',260,330),m(T[12]+2.45,14,'K.O. x13','rouge',250,330)],
 sons:[['HeavySwing',F(T[0])-9,.8],...T.slice(0,12).map((x,k)=>[cp[k%6],F(x),1]),['Heavy2',F(T[12]),1.4],['Slam',F(T[12]+2.45)-3,1.7],['KO',F(T[12]+2.45),1.2]].map(([a,b,c])=>[a,Math.round(b),c])})})}
// 12 : le temps s'arrête
video('tiktok_12_le_temps_s_arrete','v12',1,'07',3,'BETATITLE','FREE BETA TITLE',16,S=>{S(3,{sons:[['HeavySwing',24,.7],['Heavy2',33,1.2]]});S(1,{flash:1,mots:[m(0,1,'STOP','rouge',260,330)],sons:[['Swing',4,.8],['KO',16,1.2]]});S(10,{});S(2,{flash:1,mots:[m(0,2,'FIGHT!','jaune',260,330)],sons:[['Slam',0,1.3],['Heavy',2,1.2],['Heavy2',8,1],['Light',16,1]]})});
// 13 : débutant contre pro
video('tiktok_13_noob_vs_pro','v13',2,'06',1,'BETAEFFECT','FREE PIXEL EFFECT',15,S=>{S(3,{sons:[['Heavy',9,1.1],['Heavy2',33,1.2]]});
 const N=[m(0,3,'NOOB','blanc',150,190),m(0,3,'PRO','rose',190,1040)];const s=u=>Math.round(u*3*Bt);
 [[['Light',s(.12),.9],['Light2',s(.32),.9],['Heavy2',s(.58),1.4],['Tic',s(.25),.5]],[['Swing',s(.2),.7],['Heavy',s(.38),1],['KickSwing',s(.5),.7],['Heavy2',s(.62),1.4]],[['Dive',s(.1),.6],['Slam',s(.35)-2,1.5],['Heavy',s(.72),.9]],[['HeavySwing',s(.2),.8],['KO',s(.34),1.5],['Slam',s(.34),1]]].forEach((sons,i)=>S(3,{flash:i?0:1,mots:N,sons}))});
// 14 : choisis ton finisher
video('tiktok_14_choisis_ton_finisher','v14',2,'08',4,'BETAFINISH','FREE FINISHER',18,S=>{const h=['Light',6,1.1];S(3,{sons:[h,['Heavy2',26,.8]]});
 [['1. BLACK HOLE',[['Dive',16,.7],['Heavy2',38,1]]],['2. SHARK',[['Dive',14,.6],['Slam',22,1.2]]],['3. U.F.O.',[['Wall',12,.6],['Swing',36,.9]]],['4. METEOR',[['Dive',8,.7],['Slam',20,1.6]]],['5. GOD FIST',[['Dive',10,.7],['Slam',22,1.7],['KO',24,.8]]]].forEach(([n,q],i)=>S(3,{flash:1,mots:[m(0,3,'PICK YOUR FINISHER','blanc',100,250),m(0,3,n,'jaune',150,1480)],sons:[h,...q]}))},'WHICH ONE?');
