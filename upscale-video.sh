#!/usr/bin/env bash
#
# Upscale a short video and encode it for the web (H.264, no audio, faststart).
#
# Usage:
#   upscale-video INPUT OUTPUT [--height 1080] [--engine auto|esrgan|ffmpeg] [--crf 24] [--model NAME]
#
# Engines:
#   esrgan  AI upscaling with Real-ESRGAN (realesrgan-ncnn-vulkan). Adds real detail.
#           Runs frame by frame on the GPU, so it takes a few minutes for a short clip.
#           Uses REALESRGAN_BIN if set, then the copy in realesrgan/ next to this
#           script, then realesrgan-ncnn-vulkan on PATH.
#   ffmpeg  Lanczos resize plus a light sharpen. Fast, but adds no new detail.
#   auto    esrgan if it is installed, otherwise ffmpeg (the default).
#
# Upscale from the highest-quality master you have, not a web re-encode.
#
# Source in ~/Development/upscale-video. Installed in ~/.local/share/upscale-video, linked as ~/.local/bin/upscale-video.

set -euo pipefail

# Follow the ~/.local/bin link back to this script's real folder.
script_dir=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")

usage() {
	sed -n '3,19p' "$script_dir/upscale-video.sh" | sed 's/^# \{0,1\}//'
	exit 1
}

[[ $# -lt 2 ]] && usage

input=$1
output=$2
shift 2

height=1080
engine=auto
crf=24
model=realesrgan-x4plus

while [[ $# -gt 0 ]]; do
	case $1 in
		--height) height=$2; shift 2 ;;
		--engine) engine=$2; shift 2 ;;
		--crf) crf=$2; shift 2 ;;
		--model) model=$2; shift 2 ;;
		*) usage ;;
	esac
done

[[ -f $input ]] || { echo "Input not found: $input" >&2; exit 1; }
command -v ffmpeg >/dev/null || { echo "ffmpeg is required (brew install ffmpeg)." >&2; exit 1; }

bundled_bin=$script_dir/realesrgan/realesrgan-ncnn-vulkan
if [[ -n ${REALESRGAN_BIN:-} ]]; then
	esrgan_bin=$REALESRGAN_BIN
elif [[ -x $bundled_bin ]]; then
	esrgan_bin=$bundled_bin
else
	esrgan_bin=$(command -v realesrgan-ncnn-vulkan || true)
fi

if [[ $engine == auto ]]; then
	if [[ -n $esrgan_bin && -x $esrgan_bin ]]; then engine=esrgan; else engine=ffmpeg; fi
fi

fps=$(ffprobe -v error -select_streams v:0 -show_entries stream=r_frame_rate -of csv=p=0 "$input")

# Shared web encode: even width that keeps the aspect ratio, 8-bit 4:2:0 for every browser,
# no audio, and the moov atom up front so the video starts before it fully downloads.
encode_flags=(
	-c:v libx264 -preset slow -crf "$crf" -profile:v high -pix_fmt yuv420p
	-an -movflags +faststart
)

echo "Upscaling $input to ${height}p with $engine..."

if [[ $engine == esrgan ]]; then
	[[ -n $esrgan_bin && -x $esrgan_bin ]] || {
		echo "Real-ESRGAN not found. Install realesrgan-ncnn-vulkan or set REALESRGAN_BIN." >&2
		exit 1
	}

	work=$(mktemp -d)
	trap 'rm -rf "$work"' EXIT
	mkdir -p "$work/in" "$work/out"

	ffmpeg -hide_banner -loglevel error -i "$input" -fps_mode passthrough "$work/in/%05d.png"

	# Each model is trained for one upscale factor, given by the -x2/-x3/-x4
	# at the end of its name (realesrgan-x4plus is 4x).
	scale=4
	[[ $model =~ -x([234])$ ]] && scale=${BASH_REMATCH[1]}

	# The models live next to the binary in the release zip.
	"$esrgan_bin" -i "$work/in" -o "$work/out" -n "$model" -s "$scale" -f png \
		-m "$(dirname "$esrgan_bin")/models"

	# Real-ESRGAN upscales by the model's factor (720p x 4 = 2880p); scale to the target height.
	ffmpeg -hide_banner -loglevel error -y -framerate "$fps" -i "$work/out/%05d.png" \
		-vf "scale=-2:${height}:flags=lanczos" "${encode_flags[@]}" "$output"
else
	ffmpeg -hide_banner -loglevel error -y -i "$input" \
		-vf "scale=-2:${height}:flags=lanczos,unsharp=5:5:0.6:5:5:0.0" \
		"${encode_flags[@]}" "$output"
fi

ffprobe -v error -select_streams v:0 \
	-show_entries stream=width,height,bit_rate -show_entries format=size \
	-of default=nw=1 "$output"
echo "Done: $output"
