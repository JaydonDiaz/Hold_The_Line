#!/bin/bash
# Makes the clips in docs/press/ from real battles played by the game itself:
#   <scene>_vertical.mp4  1080x1920 with a caption (Shorts, TikTok, Reels)
#   <scene>.gif           a small square loop (itch page, Reddit comments, Discord), under 3 MB
#   trailer_square.mp4    the four battles one after another, 1080x1080 (X, Bluesky, Reddit)
# Usage: tools/make_clips.sh [scene ...]     (all of them, and the trailer, with none named)
# Needs ffmpeg and a screen: small game windows open while it records.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT="$PWD/docs/press"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"; touch "$OUT/.gdignore"
WHERE="Free in your browser: koaladontkare.itch.io"

# The movie writer records at the project's window size: a copy of the project with a bigger one.
rsync -a --exclude build --exclude .git ./ "$WORK/project/"
sed -i '' -E 's/^(window\/size\/)?window_width_override=.*/\1window_width_override=1080/; s/^(window\/size\/)?window_height_override=.*/\1window_height_override=1756/' "$WORK/project/project.godot"

caption() {
	case "$1" in
		king) echo "The Ogre King has come for your castle" ;;
		frost) echo "The ice is breaking and a blizzard is coming" ;;
		forest) echo "Three roads through the forest. Hold them all." ;;
		wall) echo "How many waves can your castle survive?" ;;
	esac
}

scenes=("$@"); [ $# -gt 0 ] || scenes=(king frost forest wall)
for s in "${scenes[@]}"; do
	echo "== $s"
	"$GODOT" --path "$WORK/project" --fixed-fps 30 --write-movie "$WORK/$s.avi" -s tools/clips.gd -- "$s" 14 >"$WORK/$s.log" 2>&1
	"$GODOT" --path . --audio-driver Dummy -s tools/clip_card.gd -- "$WORK/card.png" "$(caption "$s")" "$WHERE" >>"$WORK/$s.log" 2>&1
	ffmpeg -v error -y -ss 2.5 -i "$WORK/$s.avi" -i "$WORK/card.png" \
		-filter_complex "[0:v]crop=1080:1296:0:0,pad=1080:1920:0:270[a];[a][1:v]overlay,format=yuv420p[v];[0:a]loudnorm=I=-15:TP=-1.5,aresample=48000,afade=t=out:st=13.2:d=0.8[s]" \
		-map "[v]" -map "[s]" -t 14 -c:v libx264 -crf 20 -preset slow -c:a aac -b:a 160k -movflags +faststart "$OUT/${s}_vertical.mp4"
	ffmpeg -v error -y -ss 4 -t 5 -i "$WORK/$s.avi" \
		-filter_complex "crop=1000:1000:40:200,fps=12,scale=400:-1:flags=area,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" "$OUT/$s.gif"
	ffmpeg -v error -y -ss 4 -t 7 -i "$WORK/$s.avi" -vf "crop=1080:1080:0:170,format=yuv420p" \
		-af "loudnorm=I=-15:TP=-1.5,aresample=48000,afade=t=in:d=0.3,afade=t=out:st=6.6:d=0.4" -c:v libx264 -crf 18 -c:a aac -b:a 160k "$WORK/${s}_sq.mp4"
done
if [ $# -eq 0 ]; then
	for s in wall frost forest king; do echo "file '$WORK/${s}_sq.mp4'"; done >"$WORK/list.txt"
	ffmpeg -v error -y -f concat -safe 0 -i "$WORK/list.txt" -c copy -movflags +faststart "$OUT/trailer_square.mp4"
fi
ls -lh "$OUT"
