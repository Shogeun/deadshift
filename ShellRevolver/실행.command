#!/bin/zsh
project_dir="${0:A:h}"
for engine in /Applications/Godot.app/Contents/MacOS/Godot "$HOME/Desktop/Godot.app/Contents/MacOS/Godot" "$HOME/Applications/Godot.app/Contents/MacOS/Godot"; do
 if [[ -x "$engine" ]]; then
  exec "$engine" --path "$project_dir"
 fi
done
print '고도 엔진을 찾지 못했습니다. 고도에서 이 폴더의 project.godot 파일을 가져와 실행해 주세요.'
read '?엔터 키를 누르면 닫습니다.'
