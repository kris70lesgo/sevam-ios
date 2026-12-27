#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
temporary_directory=$(mktemp -d)
trap 'rm -rf "$temporary_directory"' EXIT
frame_indices=(0 1 2 3 4 5 6 7 8 7 6 5 4 3 2 1 0)
for position in "${!frame_indices[@]}"; do
    printf -v source_name 'VerifiedSinkFrame%02d' "${frame_indices[$position]}"
    printf -v frame_name '%03d.jpg' "$position"
    ln -s "$PWD/ProntoClone/Assets.xcassets/$source_name.imageset/frame.jpg" "$temporary_directory/$frame_name"
done
mkdir -p Pronto/VerifiedMotion
ffmpeg -y -hide_banner -framerate 12 -i "$temporary_directory/%03d.jpg" \
    -vf 'scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p,tpad=stop_mode=clone:stop_duration=0.25,minterpolate=fps=30:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1:scd=none' \
    -t 1.4 -an -c:v libx264 -preset medium -crf 17 -pix_fmt yuv420p \
    -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart \
    Pronto/VerifiedMotion/sink.mp4
