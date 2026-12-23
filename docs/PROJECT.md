# Inside Voyager

[The films](../README.md) · [How the music became light](MAKING-OF.md) · [Credits](CREDITS.md)

## Start with a frame

Open `docs/compare.html` in a local copy of the repository. Pick two editions and drag the line between them. The keyboard works too. Tab to the divider, then use the arrows. Home and End reveal an entire frame. Each scene links to the lines of code that made it.

The [one-file viewer](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Compare.html) includes every still. It needs no server or internet connection to compare the pictures.

## Follow the edit

These commands run from the repository root with Python 3.9 or later. They use the standard library.

```sh
python3 tools/voyager.py timeline
python3 tools/voyager.py verify ~/Downloads/Voyager-Signal-HD.mp4
python3 tools/voyager.py pack Voyager-Compare.html
```

- **timeline** reads the 35 shots in [edit.py](../src/edit.py) and the [measured clock](measurements.json). It prints each shot’s time, first 4K frame and length in frames, starting at frame zero.
- **verify** checks one or more movie files against [the export hashes](SHA256SUMS). Keep the filenames from the download. The script reads a megabyte at a time.
- **pack** builds a new copy of the offline viewer from the same 27 images. Choose a fresh filename each time.

To extract the comparison frames yourself, put all three 4K movies together in one directory. This script requires Bash and FFmpeg with HEVC decoding. It checks each source timestamp and writes the pictures to a new folder.

```sh
bash tools/extract-frames.sh ~/Downloads my-frames
```

## From the recording to the screen

| Stage | Source | What it does |
| --- | --- | --- |
| Map the flight | [Sources](../src/sources.py) · [Orbits](../src/orbits.py) · [Texture preparation](../src/prep.py) | Prepare the spacecraft model, astronomical images and JPL position samples. |
| Listen | [Beat detection](../src/score.py) · [Envelopes](../src/modulation.py) · [Performance](../src/performance.py) | Measure changes in the music and turn them into lighting cues. |
| Direct | [Shot list](../src/edit.py) · [Camera](../src/camera.py) · [Trajectories](../src/trails.py) | Place the spacecraft, camera and physical light sources at each instant. |
| Render | [Shutter](../src/film.py) · [Metal driver](../src/native/render.mm) · [Shaders](../src/shaders) | Combine several exposures per picture and render nine reels. |
| Relight | [Signal](../src/signal_cut.py) · [Surface light](../src/shaders/sourceLight.metal) · [Optics](../src/shaders/prism.metal) | Let a note light up a piece of metal or bend the whole picture. |
| Mix | [Dialogue](../src/dialogue.py) · [Mix](../src/mix.py) · [Subtitles](../src/extras.py) | Place two narration takes, the original greeting and plasma observations against the uninterrupted song. |
| Check | [Cue timing](../src/check_score.py) · [Encoding](../src/projector.py) · [Playback](../src/native/playback.mm) · [Motion](../src/native/motioncheck.mm) | Check cue delivery, frame cadence, audio alignment and playback. |

## Build the renderer

The production tools use macOS on Apple silicon, Xcode command line tools, the Metal compiler, FFmpeg and FFprobe. The native driver and shader checks can be built without the original recordings.

```sh
python3 src/attach.py --init
zsh src/build.sh
zsh src/shaders.sh
```

The first command initializes a new `work/` folder. The next two compile the renderer and assemble and check its shader library in `work/cache/`. For a different location, set `VOYAGER_WORK` to an absolute path to an empty folder before running any of the commands. Initialization refuses to take over a nonempty folder. Run `python3 src/attach.py` to check an existing layout.

To use the Python production modules, install the [additional dependencies](../src/requirements.txt) in an environment of your choice.

```sh
python3 -m pip install -r src/requirements.txt
```

### What a full render needs

The repository contains the film code, captions, selected frames and verification measurements. The finished movies are [release downloads](https://github.com/bargerwb/voyager/releases/latest). Reproducing the exact masters also requires the original music and narration recordings, prepared maps and editorial cue files. Those inputs are outside the repository.

| Under the work folder | Contents |
| --- | --- |
| `inputs/` | The music file `track.webm`, two aligned takes in `voice/` and mission audio, geometry and imagery in `assets/`. The [source list](../src/sources.py) and [orbital queries](../src/orbits.py) identify the public data. |
| `data/` | The edit clock in `timing.json` includes the recording’s SHA-256, duration, tempo and first downbeat. Each row of `harp.json` gives an onset in seconds, pitch in hertz and level in dB. Analysis generates the impulse, modulation and performance arrays. |
| `cache/` | Native binaries, the assembled Metal source and per-exposure camera buffers. |
| `output/` | Prepared maps, audio stems and picture reels in `Edit/`, checked movies in `Film/` and captions in `Extras/`. |
| `data/proof/` | Measurements from decoding and comparing the exports. |

Keep Python assertions enabled. The verification tools use them to catch a changed input, a mistimed event or an unexpected frame.

## Reading the measurements

The first downbeat lands at 0.15015 seconds. At 60,000/1,001 fps that’s frame 9. Each beat then spans exactly 30 frames. The film has 13,660 pictures in 4K and 6,830 in HD, both with 48 kHz stereo sound.

Each music-driven edition uses 50,529 shutter samples. The cue counts include 80 individually timed harp notes. A measured delay records when the first shutter sample receives the event. Light can keep growing or fading after that sample. The real-time playback measurement in [the production report](measurements.json) is from the Mac used to make the film.
