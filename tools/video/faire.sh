# bash faire.sh nom : textes, images en 3 morceaux, son, puis film
cd "$(dirname "$0")"; B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; r(){ timeout 280 "$B" -b --factory-startup --python montage.py -- "$@" 2>&1 | grep "FAIT\|Error"; }
J=v_$1.json; r textes $J; powershell -NoProfile -ExecutionPolicy Bypass -File textes.ps1 $J.txt; rm -rf s_$1
N=$(node -e "let t=0;for(const p of JSON.parse(require('fs').readFileSync('$J')).segments)t+=p.beats*60/110*30;console.log(Math.round(t))"); T=$(((N+2)/3))
r images $J 0 $T & r images $J $T $((2*T)) & r images $J $((2*T)) $N & r son $J & wait; echo $N $(ls s_$1 | wc -l)
