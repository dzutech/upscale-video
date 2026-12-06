# upscale-video

Upscale a short video and encode it for the web: H.264, no audio, faststart.

```bash
upscale-video INPUT OUTPUT [--height 1080] [--engine auto|esrgan|ffmpeg] [--crf 24] [--model NAME]
```

Run it with no arguments for full usage. Requires `ffmpeg`. The `esrgan` engine also needs
Real-ESRGAN (`realesrgan-ncnn-vulkan` and its `models/`).

## Install

Without cloning the repo:

```bash
curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/install.sh | bash
```

Or from a checkout:

```bash
./install.sh
```

Either way, it puts `upscale-video.sh` in `~/.local/share/upscale-video/` and links it as
`~/.local/bin/upscale-video`. Make sure `~/.local/bin` is on your `PATH`. Run it again to update.

It also installs the tools the script needs, skipping any that are already there:

- **ffmpeg**, with Homebrew (`brew install ffmpeg`).
- **Real-ESRGAN**: the official macOS `realesrgan-ncnn-vulkan`
  [v0.2.5.0 release](https://github.com/xinntao/Real-ESRGAN/releases/tag/v0.2.5.0) (~52 MB download).
  It is checked against a pinned SHA-256, and the binary and its `models/` are unpacked into
  `~/.local/share/upscale-video/realesrgan/`. They are not tracked in this repo.

## Uninstall

Without cloning the repo:

```bash
curl -fsSL https://raw.githubusercontent.com/dzutech/upscale-video/main/uninstall.sh | bash
```

Or from a checkout:

```bash
./uninstall.sh
```

Removes the `~/.local/bin/upscale-video` link and the `~/.local/share/upscale-video/` folder, including
Real-ESRGAN. ffmpeg stays installed, since other programs may use it (`brew uninstall ffmpeg` removes it).
