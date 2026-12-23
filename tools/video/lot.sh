# bash lot.sh nom1 nom2 ... : monte et exporte les vidéos l'une après l'autre
cd "$(dirname "$0")"; for v in "$@"; do bash faire.sh $v | tail -1; timeout 280 "/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python montage.py -- film v_$v.json 2>&1 | grep "FAIT\|Err"; done
