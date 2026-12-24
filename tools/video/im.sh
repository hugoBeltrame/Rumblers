# im.sh nom : images en 2 morceaux + son
cd "$(dirname "$0")"; J=v_$1.json; N=$(node -e "let t=0;for(const p of JSON.parse(require('fs').readFileSync('$J')).segments)t+=p.beats*60/110*30;console.log(Math.round(t))"); H=$((N/2)); mkdir -p s_$1
bash r.sh images $J 0 $H | cut -c1-60 & bash r.sh images $J $H $N | cut -c1-60 & bash r.sh son $J | cut -c1-60 & wait; ls s_$1 | wc -l
