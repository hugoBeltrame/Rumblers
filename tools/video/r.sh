cd "$(dirname "$0")"; timeout 560 "/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python film2.py -- "$@" 2>&1 | grep "FAIT\|Error"
