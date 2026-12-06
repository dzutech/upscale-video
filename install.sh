#!/usr/bin/env bash
#
# Install upscale-video: copy it to ~/.local/share/upscale-video and link it as
# ~/.local/bin/upscale-video. Run again after editing upscale-video.sh to redeploy.
#
# From a checkout it installs the local upscale-video.sh. Piped from curl (no
# checkout), it downloads upscale-video.sh from the main branch on GitHub:
#   curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/install.sh | bash
#
# It also installs what the script needs, skipping anything already there:
#   ffmpeg      with Homebrew (brew install ffmpeg)
#   Real-ESRGAN the official macOS release of realesrgan-ncnn-vulkan and its models
#               (~52 MB download), checked against a pinned SHA-256 and unpacked
#               into ~/.local/share/upscale-video/realesrgan/

set -euo pipefail

raw_url=https://raw.githubusercontent.com/dzutech/upscale-video/main/upscale-video.sh
esrgan_url=https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.5.0/realesrgan-ncnn-vulkan-20220424-macos.zip
esrgan_sha256=e0ad05580abfeb25f8d8fb55aaf7bedf552c375b5b4d9bd3c8d59764d2cc333a
share_dir=$HOME/.local/share/upscale-video
bin_link=$HOME/.local/bin/upscale-video

if [[ -e $bin_link && ! -L $bin_link ]]; then
	echo "install: $bin_link exists and is not a link; not touching it." >&2
	exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# BASH_SOURCE is empty when the script is piped into bash.
src_script=
if [[ -n ${BASH_SOURCE[0]:-} && -f ${BASH_SOURCE[0]} ]]; then
	src_script=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/upscale-video.sh
	[[ -f $src_script ]] || src_script=
fi

if [[ -z $src_script ]]; then
	src_script=$work/upscale-video.sh
	echo "Downloading $raw_url..."
	curl -fsSL "$raw_url" -o "$src_script"
fi

mkdir -p "$share_dir" "$(dirname "$bin_link")"
install -m 755 "$src_script" "$share_dir/upscale-video.sh"
ln -sfn "$share_dir/upscale-video.sh" "$bin_link"
echo "Installed upscale-video to $share_dir, linked as $bin_link."

# ffmpeg (and ffprobe, which comes with it).
if command -v ffmpeg >/dev/null && command -v ffprobe >/dev/null; then
	echo "ffmpeg: already installed."
elif command -v brew >/dev/null; then
	echo "ffmpeg: installing with Homebrew..."
	brew install ffmpeg
else
	echo "ffmpeg: not found, and Homebrew isn't installed. Install ffmpeg yourself (https://ffmpeg.org)." >&2
	exit 1
fi

# Real-ESRGAN, for the esrgan engine.
esrgan_dir=$share_dir/realesrgan
if [[ -x $esrgan_dir/realesrgan-ncnn-vulkan && -d $esrgan_dir/models ]]; then
	echo "Real-ESRGAN: already installed."
elif [[ $(uname -s) != Darwin ]]; then
	echo "Real-ESRGAN: skipped (this installer fetches the macOS build). The ffmpeg engine still works." >&2
else
	echo "Real-ESRGAN: downloading $esrgan_url..."
	curl -fL --progress-bar "$esrgan_url" -o "$work/realesrgan.zip"
	actual=$(shasum -a 256 "$work/realesrgan.zip" | cut -d' ' -f1)
	if [[ $actual != "$esrgan_sha256" ]]; then
		echo "Real-ESRGAN: checksum mismatch (got $actual); not installing it." >&2
		exit 1
	fi
	unzip -q "$work/realesrgan.zip" -d "$work/realesrgan"
	rm -rf "$esrgan_dir"
	mkdir -p "$esrgan_dir"
	# Keep the binary, models and readme; skip the sample images and video.
	mv "$work/realesrgan/realesrgan-ncnn-vulkan" "$work/realesrgan/models" \
		"$work/realesrgan/README_macos.md" "$esrgan_dir/"
	chmod 755 "$esrgan_dir/realesrgan-ncnn-vulkan"
	echo "Real-ESRGAN: installed in $esrgan_dir."
fi
