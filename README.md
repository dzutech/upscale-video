# upscale-video

Upscale a short video and encode it for the web: H.264, no audio, faststart.

```bash
upscale-video INPUT OUTPUT [--height 1080] [--engine auto|esrgan|ffmpeg] [--crf 24] [--model NAME]
```

Run it with no arguments for full usage. Requires `ffmpeg`. The `esrgan` engine also needs
Real-ESRGAN (`realesrgan-ncnn-vulkan` and its `models/`).

## Install

```bash
./install.sh
```

Copies `upscale-video.sh` to `~/.local/share/upscale-video/` and links it as
`~/.local/bin/upscale-video`. Rerun after edits.

The Real-ESRGAN binary and models (~70 MB) are not tracked here. They stay in
`~/.local/share/upscale-video/realesrgan/`. To set them up on a new machine, unzip the macOS
`realesrgan-ncnn-vulkan` release from <https://github.com/xinntao/Real-ESRGAN/releases> there.
