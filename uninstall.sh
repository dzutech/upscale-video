#!/usr/bin/env bash
#
# Uninstall upscale-video: remove the ~/.local/bin/upscale-video link and the
# ~/.local/share/upscale-video folder (the script plus the Real-ESRGAN binary and models).
#
# Works from a checkout or piped from curl:
#   curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/uninstall.sh | bash
#
# ffmpeg is left installed, since other programs may use it. Remove it yourself with
# `brew uninstall ffmpeg` if you no longer want it. This repo, if you cloned it, is not touched.

set -euo pipefail

share_dir=$HOME/.local/share/upscale-video
bin_link=$HOME/.local/bin/upscale-video
removed=0

if [[ -L $bin_link ]]; then
	target=$(readlink "$bin_link")
	if [[ $target == "$share_dir/"* ]]; then
		rm "$bin_link"
		echo "Removed link $bin_link."
		removed=1
	else
		echo "uninstall: $bin_link points to $target, not this install; not touching it." >&2
	fi
elif [[ -e $bin_link ]]; then
	echo "uninstall: $bin_link is not a link; not touching it." >&2
fi

if [[ -d $share_dir ]]; then
	rm -rf "$share_dir"
	echo "Removed $share_dir."
	removed=1
fi

if ((removed)); then
	echo "upscale-video is uninstalled. ffmpeg was left installed."
else
	echo "upscale-video is not installed; nothing to remove."
fi
