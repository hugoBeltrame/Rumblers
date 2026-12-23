// node prends.js marque | node prends.js dossier n  : copie les n dernières captures, dans l'ordre
const fs=require('fs'),S=process.env.LOCALAPPDATA+'/Roblox/tmp-capture-storage';
const L=fs.readdirSync(S).filter(f=>f.startsWith('wob')).sort((a,b)=>+a.slice(4)-+b.slice(4));
const [d,n,saut=0]=process.argv.slice(2);fs.rmSync(d,{recursive:true,force:true});fs.mkdirSync(d,{recursive:true});
L.slice(-(+n)-(+saut),L.length-saut).forEach((f,i)=>fs.copyFileSync(S+'/'+f,d+'/'+String(i).padStart(4,'0')+'.png'));console.log(L.length,L.at(-n),L.at(-1));
