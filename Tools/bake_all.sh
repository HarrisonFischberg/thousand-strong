#!/bin/zsh
# Rebuilds ThousandStrong/Resources/Models from the CC0 packs in _downloads (not shipped).
set -e
cd "$(dirname $0)/.."
K="_downloads/kenney_animated-characters-protagonists"
Q="_downloads/Animated Monster Pack by @Quaternius"
OUT=ThousandStrong/Resources/Models
W=_work/bake
mkdir -p $OUT $W
A="$K/Animations/GLB format"; M="$K/Models/GLB format"
python3 Tools/bake_poses.py "$M/character-medium.glb" $OUT/soldier_shoot.pose --anim-from "$A/shoot.glb" --anim Shoot --frames 10 --loop --socket RightHand
python3 Tools/bake_poses.py "$M/character-medium.glb" $OUT/soldier_run.pose --anim-from "$A/run.glb" --anim Run --frames 10 --loop --socket RightHand
python3 Tools/bake_poses.py "$M/character-medium.glb" $OUT/zombie_walk.pose --anim-from "$A/walk.glb" --anim Walk --frames 12 --loop
python3 Tools/bake_poses.py "$M/character-medium.glb" $OUT/zombie_death.pose --anim-from "$A/death.glb" --anim Death --frames 8
python3 Tools/bake_poses.py "$M/character-large.glb" $OUT/brute_walk.pose --anim-from "$A/walk.glb" --anim Walk --frames 14 --loop
/opt/homebrew/bin/assimp export "$Q/FBX/Dragon.fbx" $W/Dragon.glb -f glb2 >/dev/null
python3 Tools/bake_poses.py "$M/character-large.glb" $OUT/colossus_punch.pose --anim-from "$A/punch.glb" --anim Punch --frames 14 --loop
python3 Tools/bake_poses.py $W/Dragon.glb $OUT/dragon_fly.pose --anim Dragon_Flying --frames 14 --loop
python3 Tools/bake_poses.py "$Q/OBJ/Slime.obj" $OUT/slime.pose
python3 Tools/make_skins.py
python3 Tools/make_textures.py
