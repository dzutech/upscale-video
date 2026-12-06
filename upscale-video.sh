#!/usr/bin/env bash
#
# Upscale a short video and encode it for the web (H.264, no audio, faststart).
#
# Usage:
#   upscale-video INPUT OUTPUT [--height 1080] [--engine auto|esrgan|ffmpeg] [--crf 24] [--model NAME]
#   upscale-video --doctor [--deep]   Check that ffmpeg and Real-ESRGAN are ready, and say how to fix what isn't.
#                                     --deep also runs Real-ESRGAN on a tiny image to test the GPU.
#   upscale-video --help | --version
#
# Engines:
#   esrgan  AI upscaling with Real-ESRGAN (realesrgan-ncnn-vulkan). Adds real detail.
#           Runs frame by frame on the GPU, so it takes a few minutes for a short clip.
#           Uses REALESRGAN_BIN if set, then the copy in realesrgan/ next to this
#           script, then realesrgan-ncnn-vulkan on PATH.
#   ffmpeg  Lanczos resize plus a light sharpen. Fast, but adds no new detail.
#   auto    esrgan if it is installed, otherwise ffmpeg (the default).
#
# Requires ffmpeg 5.1 or newer with libx264, which you install yourself (brew install ffmpeg).
# Upscale from the highest-quality master you have, not a web re-encode.
#
# Source in ~/Development/upscale-video. Installed in ~/.local/share/upscale-video, linked as ~/.local/bin/upscale-video.

set -euo pipefail

version=1.1.0

# Follow the ~/.local/bin link back to this script's real folder.
script_dir=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")

# Print the header comment (from line 3 to the first non-comment line) as help.
print_usage() {
	awk 'NR > 2 && /^#/ { sub(/^# ?/, ""); print; next } NR > 2 { exit }' "$script_dir/upscale-video.sh"
}

usage() {
	print_usage >&2
	exit 1
}

# Find Real-ESRGAN: REALESRGAN_BIN, then the bundled copy, then PATH. Prints nothing if not found.
find_esrgan() {
	local bundled=$script_dir/realesrgan/realesrgan-ncnn-vulkan
	if [[ -n ${REALESRGAN_BIN:-} ]]; then
		echo "$REALESRGAN_BIN"
	elif [[ -x $bundled ]]; then
		echo "$bundled"
	else
		command -v realesrgan-ncnn-vulkan || true
	fi
}

# Check ffmpeg and ffprobe. Prints one line per problem; returns 1 if there is any.
# The esrgan engine passes -fps_mode, which ffmpeg added in 5.1.
ffmpeg_problems() {
	local problems=0 ver major minor
	if ! command -v ffmpeg >/dev/null; then
		echo "ffmpeg is not on PATH."
		return 1
	fi
	command -v ffprobe >/dev/null || { echo "ffprobe is not on PATH (it normally comes with ffmpeg)."; problems=1; }

	ver=$(ffmpeg -hide_banner -version 2>/dev/null | awk 'NR == 1 { print $3 }')
	if [[ $ver =~ ^n?([0-9]+)\.([0-9]+) ]]; then
		major=${BASH_REMATCH[1]} minor=${BASH_REMATCH[2]}
		if ((major < 5 || (major == 5 && minor < 1))); then
			echo "ffmpeg $ver is too old; 5.1 or newer is needed."
			problems=1
		fi
	fi
	# A version like N-12345-gabcdef is a recent development build, so it passes.

	if ! ffmpeg -hide_banner -encoders 2>/dev/null | grep -q ' libx264 '; then
		echo "ffmpeg has no libx264 encoder."
		problems=1
	fi
	return $problems
}

doctor() {
	local deep=0 failed=0 ffmpeg_path esrgan_bin models_dir problems
	[[ ${1:-} == --deep ]] && deep=1

	echo "upscale-video $version doctor"

	ffmpeg_path=$(command -v ffmpeg || true)
	if problems=$(ffmpeg_problems); then
		echo "  ok    ffmpeg $(ffmpeg -hide_banner -version | awk 'NR == 1 { print $3 }') with libx264 ($ffmpeg_path)"
	else
		while IFS= read -r line; do echo "  FAIL  $line"; done <<<"$problems"
		echo "        Fix: install or upgrade ffmpeg yourself, for example: brew install ffmpeg"
		echo "        (upscale-video does not install or remove ffmpeg.)"
		failed=1
	fi

	esrgan_bin=$(find_esrgan)
	if [[ -z $esrgan_bin || ! -x $esrgan_bin ]]; then
		echo "  warn  Real-ESRGAN not found, so only the ffmpeg engine works."
		echo "        Fix: rerun install.sh, or set REALESRGAN_BIN."
	else
		models_dir=$(dirname "$esrgan_bin")/models
		if [[ ! -f $models_dir/realesrgan-x4plus.param || ! -f $models_dir/realesrgan-x4plus.bin ]]; then
			echo "  FAIL  Real-ESRGAN at $esrgan_bin, but the default model is missing from $models_dir."
			echo "        Fix: rerun install.sh."
			failed=1
		else
			echo "  ok    Real-ESRGAN ($esrgan_bin)"
			if ((deep)); then
				if esrgan_smoke_test "$esrgan_bin" "$models_dir"; then
					echo "  ok    Real-ESRGAN upscaled a test image on the GPU"
				else
					echo "  FAIL  Real-ESRGAN could not upscale a test image (GPU or Vulkan problem?)."
					failed=1
				fi
			fi
		fi
	fi

	if ((failed)); then
		echo "Some checks failed."
		return 1
	fi
	echo "All checks passed."
}

# Upscale a tiny generated image to prove the binary, models and GPU work together.
esrgan_smoke_test() {
	local bin=$1 models=$2 tmp ok=1
	command -v ffmpeg >/dev/null || return 1
	tmp=$(mktemp -d)
	if ffmpeg -hide_banner -loglevel error -f lavfi -i testsrc=size=32x32 -frames:v 1 "$tmp/in.png" &&
		"$bin" -i "$tmp/in.png" -o "$tmp/out.png" -n realesrgan-x4plus -s 4 -m "$models" >/dev/null 2>&1 &&
		[[ -s $tmp/out.png ]]; then
		ok=0
	fi
	rm -rf "$tmp"
	return $ok
}

case ${1:-} in
	--doctor) shift; doctor "$@"; exit ;;
	-h | --help) print_usage; exit 0 ;;
	-v | --version) echo "upscale-video $version"; exit 0 ;;
esac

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
if ! problems=$(ffmpeg_problems); then
	echo "$problems" >&2
	echo "Install or upgrade ffmpeg yourself (for example: brew install ffmpeg). Run upscale-video --doctor for details." >&2
	exit 1
fi

esrgan_bin=$(find_esrgan)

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
		echo "Real-ESRGAN not found. Rerun install.sh, or set REALESRGAN_BIN." >&2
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
