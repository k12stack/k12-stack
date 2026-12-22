#!/usr/bin/env bash
# Graded pictures in, the app's two files out: OpeningFilm.mp4 (HEVC, 10-bit so the night has no bands, no sound
# track) and the still picture for Reduce Motion. Usage: encode.sh GRADED_DIR RESOURCES_DIR
set -euo pipefail
in=$1; out=$2
ffmpeg -y -loglevel error -framerate 30 -i "$in/%04d.png" -an -map_metadata -1 \
  -vf "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p10le" \
  -c:v libx265 -preset slow -crf 20 -tag:v hvc1 -x265-params "log-level=error:keyint=30:colorprim=bt709:transfer=bt709:colormatrix=bt709" \
  -color_primaries bt709 -color_trc bt709 -colorspace bt709 -movflags +faststart "$out/OpeningFilm.mp4"
last=$(ls "$in" | tail -1)
ffmpeg -y -loglevel error -i "$in/$last" -map_metadata -1 -q:v 2 -pix_fmt yuvj444p "$out/Assets.xcassets/OpeningStill.imageset/OpeningStill.jpg"
ls -l "$out/OpeningFilm.mp4" "$out/Assets.xcassets/OpeningStill.imageset/OpeningStill.jpg"
