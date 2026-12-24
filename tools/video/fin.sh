# fin.sh nom : export + vérification + copie légère
cd "$(dirname "$0")"; B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
bash r.sh film v_$1.json | cut -c1-60; "$B" -b --factory-startup --python leger.py -- C:/Users/hugo1/Desktop/claude/Rumblers-videos/$1.mp4 "$(cygpath -m $PWD)/leger/$1.mp4" 2>&1 | grep "^FAIT\|Error"; "$B" -b --factory-startup --python ver2.py 2>&1 | grep CLIP
