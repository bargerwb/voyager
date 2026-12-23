# Voyager

*How do you tell someone how fast to play a record if they’ve never heard of a second?*

[![Voyager glides past Saturn as a band of color travels through its rings](docs/frames/saturn-signal.jpg)](https://github.com/bargerwb/voyager/releases/latest)

**[Start with Signal in HD](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Signal-HD.mp4)** · [Project it in 4K](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Signal-4K.mp4) · [Compare the pictures](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Compare.html)

This started with a projector, a favorite Daft Punk track and a question about the Golden Record. In the time it takes to play **“Voyager”** once, the film follows two spacecraft from Earth into interstellar space. Stay for the last voice.

A film by Bill Barger, made with AI assistance. [Music, voices and imagery](docs/CREDITS.md)

## Three ways to watch

Each download is the complete **3:48** film. All three editions share the same 35 shots, narration and soundtrack.

| Edition | HD · 1080p | 4K · 2160p |
| --- | --- | --- |
| **Voyager** | [372 MB](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-HD.mp4) | [1.56 GB](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-4K.mp4) |
| **Signal** | [436 MB](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Signal-HD.mp4) | [1.73 GB](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Signal-4K.mp4) |
| **Psychedelic** | [583 MB](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Psychedelic-HD.mp4) | [1.92 GB](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Psychedelic-4K.mp4) |

**Voyager** is the original documentary cut, called *Classic* in the viewer. In **Signal**, the bass moves through Saturn’s rings and harp notes light up the antenna. **Psychedelic** lets the music bend the whole picture, with bright flashes and rapid color changes.

HD uses H.264 at 29.97 fps. For a projector that handles 10-bit HEVC, choose 4K at 59.94 fps. Both sizes are 16:9 SDR with stereo sound.

[All downloads](https://github.com/bargerwb/voyager/releases/latest) · [English subtitles for every edition](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager.en.srt) · [Movie checksums](docs/SHA256SUMS)

## One moment, three pictures

| Classic | Signal | Psychedelic |
| --- | --- | --- |
| ![The spacecraft passes the Moon with Earth behind it](docs/frames/departure-classic.jpg) | ![A green aurora curls around Earth](docs/frames/departure-signal.jpg) | ![Ribbons of colored light stretch past Voyager](docs/frames/departure-psychedelic.jpg) |

At **00:43.510** the camera is in exactly the same place in all three films. [Download the frame viewer](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Compare.html), open it in a browser and drag the divider across nine scenes. All 27 stills are built in.

## How the film works

[**How the music became light**](docs/MAKING-OF.md) follows a sound from the needle to the dish, shows why a volcano once floated above Io and explains the one shot where the effects stop.

- **Flight** · [Trajectories](src/trails.py) · [Camera](src/camera.py) · [35 shots](src/edit.py)
- **Sound** · [Beat detection](src/score.py) · [Instrument cues](src/performance.py) · [Narration](src/dialogue.py) · [Mix](src/mix.py)
- **Picture** · [Renderer](src/native/render.mm) · [Shaders](src/shaders) · [Signal](src/signal_cut.py) · [Psychedelic](src/prism.py)

With a local copy, open `docs/compare.html` or run `python3 tools/voyager.py timeline` to explore the edit without the production media.

[Project guide](docs/PROJECT.md) · [Production measurements](docs/measurements.json) · [Credits](docs/CREDITS.md)
