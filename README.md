[![add-on registry](https://img.shields.io/badge/DDEV-Add--on_Registry-blue)](https://addons.ddev.com)
[![tests](https://github.com/RobLoach/ddev-kokoro/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/RobLoach/ddev-kokoro/actions/workflows/tests.yml?query=branch%3Amain)
[![last commit](https://img.shields.io/github/last-commit/RobLoach/ddev-kokoro)](https://github.com/RobLoach/ddev-kokoro/commits)
[![release](https://img.shields.io/github/v/release/RobLoach/ddev-kokoro)](https://github.com/RobLoach/ddev-kokoro/releases/latest)

# DDEV Kokoro

## Overview

This add-on integrates [Kokoro-FastAPI](https://github.com/remsky/Kokoro-FastAPI), a text-to-speech server for the [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) model, into your [DDEV](https://ddev.com/) project. It provides an OpenAI-compatible speech API and a web interface for generating audio.

## Features

- **Web interface**: generate and play speech in the browser with `ddev kokoro`
- **OpenAI-compatible API**: works with any OpenAI client at `http://kokoro:8880/v1`
- **Works offline**: the Kokoro-82M model ships in the image, so nothing downloads or checks Hugging Face at start
- **Health check**: `ddev start` waits until Kokoro is ready to take requests
- **Configurable**: change the image, ports and Kokoro settings in `.ddev/.env.kokoro`

## Installation

```bash
ddev add-on get RobLoach/ddev-kokoro
ddev restart
```

After installation, make sure to commit the `.ddev` directory to version control. The first start pulls a 3.1 GB image that includes the model, so it can take a while.

## Usage

| Command | Description |
| ------- | ----------- |
| `ddev kokoro` | Open the Kokoro web interface in your browser |
| `ddev kokoro docs` | Open the API documentation in your browser |
| `ddev kokoro speak "Hello World!"` | Speak text through your speakers |
| `ddev describe` | View service status and used ports for Kokoro |
| `ddev logs -s kokoro` | Check Kokoro logs |
| `ddev ssh -s kokoro` | Open a shell in the Kokoro container |

### Speak

`ddev kokoro speak` sends text to Kokoro and plays the result on your computer:

```bash
ddev kokoro speak "Hello World!"
ddev kokoro speak --voice=bf_emma --speed=1.2 "Cheerio!"
echo "Text from another command." | ddev kokoro speak
ddev kokoro speak --output=hello.wav "Save this instead of playing it."
```

| Option | Description |
| ------ | ----------- |
| `--voice=NAME` | Voice to use, defaults to `KOKORO_DEFAULT_VOICE` |
| `--speed=N` | Speaking speed, `1.0` is normal |
| `--output=FILE` | Save the WAV file instead of playing it |

It plays audio with `afplay` on macOS and Windows' built-in player on Windows. On Linux it uses the first of `pw-play`, `paplay`, `aplay`, `ffplay`, `mpv` or `play` (SoX) that's installed, and falls back to Windows' player under WSL.

### Endpoints

| Where | URL |
| ----- | --- |
| Web interface | `https://<project>.ddev.site:8881/web/` |
| API documentation | `https://<project>.ddev.site:8881/docs` |
| API from the host | `https://<project>.ddev.site:8881/v1` |
| API from the `web` container | `http://kokoro:8880/v1` |

### Example

```bash
ddev exec "curl -s http://kokoro:8880/v1/audio/speech \
  -H 'Content-Type: application/json' \
  -d '{\"model\":\"kokoro\",\"input\":\"Hello from D Dev!\",\"voice\":\"af_heart\"}' \
  -o hello.mp3"

play hello.mp3
```

Any OpenAI-compatible client works by pointing its base URL at `http://kokoro:8880/v1`. The `web` container has this URL in the `KOKORO_BASE_URL` environment variable, so code can read it instead of hard-coding it, such as `getenv('KOKORO_BASE_URL')` in PHP or `process.env.KOKORO_BASE_URL` in Node.js. See the [Kokoro-FastAPI documentation](https://github.com/remsky/Kokoro-FastAPI) for voices, voice mixing, streaming, and other options.

## Configuration

While the defaults should funtion in most cases, it is possible to change how Kokoro functions by modifying `.ddev/.env.kokoro`.

| Variable | Default | Description |
| -------- | ------- | ----------- |
| `KOKORO_DOCKER_IMAGE` | `ghcr.io/remsky/kokoro-fastapi-cpu:latest` | Docker image to run, such as a pinned version or the GPU image |
| `KOKORO_HTTP_PORT` | `8880` | Port for the web interface and API over HTTP |
| `KOKORO_HTTPS_PORT` | `8881` | Port for the web interface and API over HTTPS |
| `KOKORO_DEFAULT_VOICE` | `af_heart` | Voice used when a request doesn't name one, also preselected in the web interface |
| `KOKORO_DEFAULT_VOICE_CODE` | (none) | Language code to force for every voice, instead of taking it from the voice name's first letter |

These can also be set with `ddev dotenv set .ddev/.env.kokoro`:

```
ddev dotenv set .ddev/.env.kokoro --kokoro-default-voice=bf_emma
ddev dotenv set .ddev/.env.kokoro --kokoro-default-voice-code=b
ddev dotenv set .ddev/.env.kokoro --kokoro-docker-image="ghcr.io/remsky/kokoro-fastapi-cpu:v0.9.2"
ddev dotenv set .ddev/.env.kokoro --kokoro-http-port=9880 --kokoro-https-port=9881
ddev restart
```

### NVIDIA GPU

Kokoro runs on the CPU by default. With an NVIDIA GPU and the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html) installed, add a `.ddev/docker-compose.kokoro_gpu.yaml`:

```yaml
services:
  kokoro:
    image: ghcr.io/remsky/kokoro-fastapi-gpu:latest
    # image: ghcr.io/remsky/kokoro-fastapi-gpu:latest-cu128 # For NVIDIA RTC 50-series
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: all
              capabilities: [gpu]
```

Afterwards, you'll have to run `ddev restart`.

## Credits

**Contributed and maintained by [@RobLoach](https://github.com/RobLoach)**
