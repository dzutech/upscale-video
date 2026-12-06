#!/usr/bin/env bash
#
# Uninstall upscale-video.
#
# Usage:
#   ./uninstall.sh [--dry-run]
#   curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/uninstall.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/uninstall.sh | bash -s -- --dry-run
#
# Removes only what install.sh added: the ~/.local/bin/upscale-video link and the
# ~/.local/share/upscale-video folder (the script and Real-ESRGAN). It checks first, prints the
# plan, then removes only what is there, so a rerun is safe. --dry-run stops after the plan.
#
# ffmpeg is not touched: install.sh never installs it, so removing it is up to you.
# A cloned copy of this repo is not touched either.

set -euo pipefail

share_dir=$HOME/.local/share/upscale-video
bin_link=$HOME/.local/bin/upscale-video
script_dest=$share_dir/upscale-video.sh

dry_run=0
case ${1:-} in
	'') ;;
	--dry-run) dry_run=1 ;;
	-h | --help)
		if [[ -f ${BASH_SOURCE[0]:-} ]]; then
			awk 'NR > 2 && /^#/ { sub(/^# ?/, ""); print; next } NR > 2 { exit }' "${BASH_SOURCE[0]}"
		else
			echo "Usage: uninstall.sh [--dry-run]"
		fi
		exit 0 ;;
	*) echo "uninstall: unknown option: $1 (try --dry-run or --help)" >&2; exit 2 ;;
esac

# ---- Get ----

if [[ -L $bin_link ]]; then
	if [[ $(readlink "$bin_link") == "$script_dest" ]]; then link_state=ours; else link_state=foreign; fi
elif [[ -e $bin_link ]]; then
	link_state=foreign
else
	link_state=absent
fi
[[ -e $share_dir ]] && folder_state=present || folder_state=absent

# ---- Test ----

plan=()
[[ $link_state == ours ]] && plan+=("Remove the link $bin_link")
[[ $folder_state == present ]] && plan+=("Remove $share_dir ($(du -sh "$share_dir" | awk '{ print $1 }'), script and Real-ESRGAN)")

[[ $link_state == foreign ]] &&
	echo "uninstall: $bin_link is not a link to $script_dest, so it isn't ours; leaving it." >&2

if ((${#plan[@]} == 0)); then
	echo "upscale-video is not installed; nothing to remove."
	exit 0
fi
echo "Plan:"
printf '  - %s\n' "${plan[@]}"
echo "ffmpeg is not touched (install.sh never installs it)."

if ((dry_run)); then
	echo
	echo "Dry run: nothing was changed."
	exit 0
fi

# ---- Set: link first, so an interrupted run never leaves a link to a missing script. ----

echo
if [[ $link_state == ours ]]; then
	rm "$bin_link"
	echo "Removed $bin_link."
fi
if [[ $folder_state == present ]]; then
	rm -rf "$share_dir"
	echo "Removed $share_dir."
fi
echo "upscale-video is uninstalled."
