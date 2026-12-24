# grab.sh dossier premier nombre
S=$LOCALAPPDATA/Roblox/tmp-capture-storage; cd "$(dirname "$0")"; rm -rf $1; mkdir $1; i=0
for f in $(ls $S | sed 's/wob-//' | sort -n | awk -v a=$2 '$1>=a' | head -$3); do cp $S/wob-$f $1/$(printf %04d $i).png; i=$((i+1)); done; echo $1 $i dernier $f
