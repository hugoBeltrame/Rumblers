// node prends2.js dossier premierNuméro : copie toutes les captures à partir de ce numéro
const fs=require('fs'),S=process.env.LOCALAPPDATA+'/Roblox/tmp-capture-storage';const [d,p]=process.argv.slice(2);
const L=fs.readdirSync(S).filter(f=>f.startsWith('wob')).map(f=>[+f.slice(4),f]).sort((a,b)=>a[0]-b[0]).filter(x=>x[0]>=+p);fs.mkdirSync(d,{recursive:true});
L.forEach((x,i)=>{const t=d+'/'+String(i).padStart(4,'0')+'.png';if(!fs.existsSync(t)||fs.statSync(t).size!=fs.statSync(S+'/'+x[1]).size)fs.copyFileSync(S+'/'+x[1],t)});console.log(L.length,L[0]?.[1])
