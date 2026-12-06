#!/usr/bin/env bash
#
# Install or update upscale-video.
#
# Usage:
#   ./install.sh [--dry-run]
#   curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/install.sh | bash -s -- --dry-run
#
# It works in three steps: check what is installed, print the plan, then change only what the
# plan lists. Rerunning is safe, and after an interrupted run a rerun finishes what is left.
# --dry-run stops after printing the plan.
#
# What it manages, all inside its own folders:
#   ~/.local/share/upscale-video/upscale-video.sh   from this checkout, or from GitHub when piped
#   ~/.local/bin/upscale-video                       link to the script
#   ~/.local/share/upscale-video/realesrgan/         Real-ESRGAN v0.2.5.0 for macOS (~52 MB download,
#                                                    checked against a pinned SHA-256)
#
# It never installs ffmpeg. At the end it runs upscale-video --doctor, which says whether ffmpeg
# is missing or unsuitable and how to install it yourself.

set -euo pipefail

raw_url=https://raw.githubusercontent.com/dzutech/upscale-video/main/upscale-video.sh
esrgan_url=https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.5.0/realesrgan-ncnn-vulkan-20220424-macos.zip
esrgan_zip_sha256=e0ad05580abfeb25f8d8fb55aaf7bedf552c375b5b4d9bd3c8d59764d2cc333a
esrgan_bin_sha256=c1c35d92079085de96b9d547fd7e4464bc8a2e9ccf28d7b8c712d72ade91b7cc
esrgan_models=(
	realesr-animevideov3-x2 realesr-animevideov3-x3 realesr-animevideov3-x4
	realesrgan-x4plus realesrgan-x4plus-anime
)

share_dir=$HOME/.local/share/upscale-video
bin_link=$HOME/.local/bin/upscale-video
script_dest=$share_dir/upscale-video.sh
esrgan_dir=$share_dir/realesrgan
staging=$share_dir/.staging

dry_run=0
case ${1:-} in
	'') ;;
	--dry-run) dry_run=1 ;;
	-h | --help)
		if [[ -f ${BASH_SOURCE[0]:-} ]]; then
			awk 'NR > 2 && /^#/ { sub(/^# ?/, ""); print; next } NR > 2 { exit }' "${BASH_SOURCE[0]}"
		else
			echo "Usage: install.sh [--dry-run]"
		fi
		exit 0 ;;
	*) echo "install: unknown option: $1 (try --dry-run or --help)" >&2; exit 2 ;;
esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

sha256() { shasum -a 256 "$1" | cut -d' ' -f1; }

# ---- Get: read the current state. Nothing is changed here. ----

# The script to install: the checkout's copy, or the main branch on GitHub when piped into bash
# (BASH_SOURCE is empty then).
src_script=
if [[ -n ${BASH_SOURCE[0]:-} && -f ${BASH_SOURCE[0]} ]]; then
	src_script=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/upscale-video.sh
	[[ -f $src_script ]] || src_script=
fi
if [[ -z $src_script ]]; then
	src_script=$work/upscale-video.sh
	echo "Fetching $raw_url to compare..."
	curl -fsSL "$raw_url" -o "$src_script"
fi

if [[ ! -f $script_dest ]]; then
	script_state=missing
elif cmp -s "$src_script" "$script_dest"; then
	script_state=ok
else
	script_state=outdated
fi

if [[ -L $bin_link ]]; then
	if [[ $(readlink "$bin_link") == "$script_dest" ]]; then link_state=ok; else link_state=foreign; fi
elif [[ -e $bin_link ]]; then
	link_state=foreign
else
	link_state=missing
fi

esrgan_installed() {
	[[ -x $esrgan_dir/realesrgan-ncnn-vulkan ]] || return 1
	[[ $(sha256 "$esrgan_dir/realesrgan-ncnn-vulkan") == "$esrgan_bin_sha256" ]] || return 1
	local m
	for m in "${esrgan_models[@]}"; do
		[[ -f $esrgan_dir/models/$m.param && -f $esrgan_dir/models/$m.bin ]] || return 1
	done
}
if [[ $(uname -s) != Darwin ]]; then
	esrgan_state=unsupported
elif esrgan_installed; then
	esrgan_state=ok
elif [[ -e $esrgan_dir ]]; then
	esrgan_state=outdated
else
	esrgan_state=missing
fi

[[ -e $staging ]] && leftovers=1 || leftovers=0

# ---- Test: work out the plan. ----

if [[ $link_state == foreign ]]; then
	echo "install: $bin_link exists and is not a link to $script_dest; not touching it." >&2
	echo "         Move it aside and rerun." >&2
	exit 1
fi

plan=()
((leftovers)) && plan+=("Remove leftovers of an interrupted run ($staging)")
case $script_state in
	missing) plan+=("Install the script to $script_dest") ;;
	outdated) plan+=("Update the script at $script_dest") ;;
esac
[[ $link_state == missing ]] && plan+=("Link $bin_link to the script")
case $esrgan_state in
	missing) plan+=("Download and install Real-ESRGAN v0.2.5.0 into $esrgan_dir (~52 MB)") ;;
	outdated) plan+=("Replace the incomplete or different Real-ESRGAN in $esrgan_dir with v0.2.5.0 (~52 MB)") ;;
esac

echo "upscale-video install"
echo "  script       $script_state"
echo "  link         $link_state"
echo "  Real-ESRGAN  $esrgan_state"
echo "  ffmpeg       not managed (checked by upscale-video --doctor)"
echo
if ((${#plan[@]} == 0)); then
	echo "Nothing to change: everything is up to date."
else
	echo "Plan:"
	printf '  - %s\n' "${plan[@]}"
fi

if ((dry_run)); then
	echo
	echo "Dry run: nothing was changed."
	exit 0
fi

# ---- Set: apply the plan, each step safe to redo if it is interrupted. ----

if ((leftovers)); then
	rm -rf "$staging"
fi

if [[ $script_state != ok ]]; then
	mkdir -p "$share_dir"
	# Write beside the target, then rename, so the script is never half-written.
	install -m 755 "$src_script" "$script_dest.new"
	mv -f "$script_dest.new" "$script_dest"
	echo "Installed the script."
fi

if [[ $link_state == missing ]]; then
	mkdir -p "$(dirname "$bin_link")"
	ln -s "$script_dest" "$bin_link"
	echo "Linked $bin_link."
fi

if [[ $esrgan_state == missing || $esrgan_state == outdated ]]; then
	# Build the new copy in a staging folder on the same disk, then swap it in with renames.
	# An interruption leaves either the old copy, no copy, or the staging folder: a rerun
	# sees each of those and finishes the job.
	mkdir -p "$staging"
	echo "Downloading $esrgan_url..."
	curl -fL --progress-bar "$esrgan_url" -o "$staging/realesrgan.zip"
	actual=$(sha256 "$staging/realesrgan.zip")
	if [[ $actual != "$esrgan_zip_sha256" ]]; then
		rm -rf "$staging"
		echo "install: Real-ESRGAN download failed its checksum (got $actual); nothing was replaced." >&2
		exit 1
	fi
	unzip -q "$staging/realesrgan.zip" -d "$staging/unzipped"
	mkdir "$staging/realesrgan"
	# Keep the binary, models and readme; skip the sample images and video.
	mv "$staging/unzipped/realesrgan-ncnn-vulkan" "$staging/unzipped/models" \
		"$staging/unzipped/README_macos.md" "$staging/realesrgan/"
	chmod 755 "$staging/realesrgan/realesrgan-ncnn-vulkan"
	[[ -e $esrgan_dir ]] && mv "$esrgan_dir" "$staging/old"
	mv "$staging/realesrgan" "$esrgan_dir"
	rm -rf "$staging"
	echo "Installed Real-ESRGAN."
fi

echo
"$bin_link" --doctor || {
	echo
	echo "upscale-video is installed, but fix the items above before using it."
}
