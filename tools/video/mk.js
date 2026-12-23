// node mk.js nom dossier titre style  -> v_nom.json : le style de la vidéo 1 (un titre géant, un plan tous les 2 temps)
const [,,nom,dir,titre,min='01',mus='0',nPlans='8']=process.argv,n=+nPlans,L=34;
const sons=[['Light','KO'],['Slam','KO'],['Light2','Heavy'],['Slam','Heavy'],['Heavy','Light'],['Slam','Heavy2'],['Heavy','KO'],['KO','Heavy2']];
const seg=[];for(let i=0;i<n;i++)seg.push({dir,start:i*L,len:L,from:0,beats:2,mots:[[0,9,titre,'inv',176,960]],sons:[['KickSwing',4,.6],[sons[i%8][0],13,1.1]]});
seg.push({dir,start:n*L,len:100,beats:6,carte:1,titre,sons:[['KO',0,.8]]});
require('fs').writeFileSync(`v_${nom}.json`,JSON.stringify({nom,miniature:min,musique:+mus,sortie:`C:/Users/hugo1/Desktop/claude/Rumblers-videos/${nom}.mp4`,segments:seg}));
