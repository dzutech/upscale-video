#!/usr/bin/env bash
#
# Install upscale-video: copy it to ~/.local/share/upscale-video and link it as
# ~/.local/bin/upscale-video. Run again after editing upscale-video.sh to redeploy.
#
# From a checkout it installs the local upscale-video.sh. Piped from curl (no
# checkout), it downloads upscale-video.sh from the main branch on GitHub:
#   curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/install.sh | bash
#
# The Real-ESRGAN binary and models (~70 MB) are not in this repo. They live in
# ~/.local/share/upscale-video/realesrgan/ and this script leaves them alone.

set -euo pipefail

raw_url=https://raw.githubusercontent.com/dzutech/upscale-video/main/upscale-video.sh
share_dir=$HOME/.local/share/upscale-video
bin_link=$HOME/.local/bin/upscale-video

if [[ -e $bin_link && ! -L $bin_link ]]; then
	echo "install: $bin_link exists and is not a link; not touching it." >&2
	exit 1
fi

# BASH_SOURCE is empty when the script is piped into bash.
src_script=
if [[ -n ${BASH_SOURCE[0]:-} && -f ${BASH_SOURCE[0]} ]]; then
	src_script=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/upscale-video.sh
	[[ -f $src_script ]] || src_script=
fi

if [[ -z $src_script ]]; then
	work=$(mktemp -d)
	trap 'rm -rf "$work"' EXIT
	src_script=$work/upscale-video.sh
	echo "Downloading $raw_url..."
	curl -fsSL "$raw_url" -o "$src_script"
fi

mkdir -p "$share_dir" "$(dirname "$bin_link")"
install -m 755 "$src_script" "$share_dir/upscale-video.sh"
ln -sfn "$share_dir/upscale-video.sh" "$bin_link"
echo "Installed upscale-video to $share_dir, linked as $bin_link."

if [[ ! -x $share_dir/realesrgan/realesrgan-ncnn-vulkan ]]; then
	cat <<MSG
Note: Real-ESRGAN is not installed, so only the ffmpeg engine will work.
For AI upscaling, unzip the macOS realesrgan-ncnn-vulkan release from
https://github.com/xinntao/Real-ESRGAN/releases into $share_dir/realesrgan/
(the binary and its models/ folder).
MSG
fi
