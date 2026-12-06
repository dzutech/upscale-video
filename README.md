# upscale-video

Upscale a short video and encode it for the web: H.264, no audio, faststart.

```bash
upscale-video INPUT OUTPUT [--height 1080] [--engine auto|esrgan|ffmpeg] [--crf 24] [--model NAME]
upscale-video --doctor [--deep]
```

Run it with no arguments for full usage.

## Requirements

- **ffmpeg 5.1 or newer, with libx264.** You install it yourself; upscale-video never installs or
  removes it. On macOS: `brew install ffmpeg`.
- **Real-ESRGAN**, for the `esrgan` engine. The installer sets this up for you on macOS.

`upscale-video --doctor` checks both and says how to fix anything missing. `--doctor --deep` also
upscales a tiny test image to prove the GPU works.

## Install

Without cloning the repo:

```bash
curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/install.sh | bash
```

Or from a checkout:

```bash
./install.sh
```

The installer checks what is already there, prints a plan, and changes only what the plan lists.
Rerunning it is safe: it reports "up to date" or finishes whatever an interrupted run left. Add
`--dry-run` to see the plan without changing anything (piped: `| bash -s -- --dry-run`).

It manages, and only ever touches, these:

- `~/.local/share/upscale-video/upscale-video.sh`, from the checkout or, when piped, from `main` on GitHub.
- `~/.local/bin/upscale-video`, a link to the script. Make sure `~/.local/bin` is on your `PATH`.
- `~/.local/share/upscale-video/realesrgan/`: the official macOS `realesrgan-ncnn-vulkan`
  [v0.2.5.0 release](https://github.com/xinntao/Real-ESRGAN/releases/tag/v0.2.5.0) and its models
  (~52 MB download, checked against a pinned SHA-256). It is not tracked in this repo.

It finishes by running `upscale-video --doctor`.

## Uninstall

Without cloning the repo:

```bash
curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/uninstall.sh | bash
```

Or from a checkout:

```bash
./uninstall.sh
```

Removes only what the installer added: the `~/.local/bin/upscale-video` link and the
`~/.local/share/upscale-video/` folder, including Real-ESRGAN. It also prints a plan first, is safe
to rerun, and takes `--dry-run`. ffmpeg is never touched, since the installer never installed it.
