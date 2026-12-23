# How the music became light

[Voyager](../README.md) · [Compare the frames](https://github.com/bargerwb/voyager/releases/download/v1.0.0/Voyager-Compare.html) · [Download the films](https://github.com/bargerwb/voyager/releases/tag/v1.0.0)

A needle lands on a record. More than three minutes later, a wave leaves an antenna. Those two images started as the same idea. What if you could watch a sound travel all the way off Earth?

![A pulse spreads outward where the stylus meets the record in Signal](frames/needle-signal.jpg)

## 00:04 · Two clocks

The turntable has to obey the [instructions on the record cover](https://science.nasa.gov/mission/voyager/golden-record-cover/). One revolution takes **3.6 seconds**. The cut has to obey Daft Punk.

[The first analysis](../src/score.py) looked for sharp changes in the recording. Fitting the grid to 421 attacks gave a tempo very close to 120 BPM. The difference matters. Cut at exactly 120 and the picture would be almost a quarter of a second ahead by the end.

The solution came out beautifully in frames. The first beat lands on frame 9. Each beat after that takes 30 frames at 60,000/1,001 frames per second. That’s 0.5005 seconds per beat, or about 119.88 BPM. The [shot list](../src/edit.py) uses this clock. The [disc](../src/edit.py#L128-L150) turns in elapsed time.

| Classic | Signal | Psychedelic |
| --- | --- | --- |
| ![Gold record and label](frames/record-classic.jpg) | ![Colored light runs around the grooves](frames/record-signal.jpg) | ![The disc folds into a flower of colored light](frames/record-psychedelic.jpg) |

## 00:58 · What should move?

An early favorite was a glint on the spacecraft that caught the beat. That suggested a rule for *Signal*. Give instruments something in the scene to play.

[The analysis](../src/performance.py) follows sixteen frequency bands. It picks out drum hits, tracks the strength and pitch of notes, and gives each event its own decay. That lets the previous note hang in the air when the next one arrives. Eighty harp notes were timed individually.

[The surface lighting](../src/shaders/sourceLight.metal) sends those notes across the dish. Jupiter gets its own weather. *Psychedelic* takes the same cues into the [lens](../src/shaders/prism.metal) and lets the effect reach the edges of the picture.

| Classic | Signal | Psychedelic |
| --- | --- | --- |
| ![Voyager passing Jupiter](frames/jupiter-classic.jpg) | ![Light gathers along Jupiter’s south pole](frames/jupiter-signal.jpg) | ![Broad colors surround the boom and reflector](frames/jupiter-psychedelic.jpg) |

## 01:21 · The floating volcano

The first screening caught a problem. Io was rotating under an enormous cloud that stayed fixed on the screen. There was no convincing place where the eruption began.

![An orange jet rises from the rim of Io into a fan of gas and dust](frames/pele-signal.jpg)

The [repair](../src/repair.py#L4-L19) starts on a [USGS map of Io](https://astrogeology.usgs.gov/search/map/io_galileo_ssi_global_color_merge_mosaic_1km). The ground, vent and plume share [one rotating point and two local directions](../src/edit.py#L19-L42). The [particle paths](../src/shaders/particles.metal#L118-L151) rise from there. The camera then drops toward an [imagined lava lake](../src/shaders/caldera.metal).

[The registration test](../src/repair.py) follows the vent for all 420 frames of the globe shots. Its largest drift on the source map was under a thousandth of a texture pixel.

## 01:41 · Another record

![A fan of pastel bands passes through Saturn’s rings behind the spacecraft](frames/saturn-signal.jpg)

The grooves have come back. A [bass pulse](../src/shaders/worlds.metal#L250-L279) travels outward through the ice. Each patch of ice gets its color from its distance to the planet and the strength of the note. When the camera moves, the pulse stays in the rings.

The two routes separate here. [JPL Horizons](https://ssd.jpl.nasa.gov/horizons/) supplied positions for the trajectory views. The [curves](../src/trails.py) connect those samples. The orange path belongs to Voyager 1, the blue one to Voyager 2. The film puts the two Saturn encounters together so you can see the split.

## 02:30 · Leave one image alone

Just before the turn home, the harp can turn a dish into a pinwheel.

| Signal | Psychedelic |
| --- | --- |
| ![The Sun appears over Voyager’s antenna](frames/turn-signal.jpg) | ![The reflected Sun traces a pinwheel](frames/turn-psychedelic.jpg) |

Then all three films step back. For eight seconds the camera moves across [Voyager 1’s photograph of Earth](https://science.nasa.gov/photojournal/pale-blue-dot-revisited/). The dot is in the original image. The renderer puts no marker over it. [One of the checks](../src/check_score.py) specifically tests that the musical effects are off for this shot.

## 03:07 · The answer

![Colored rings of radio energy peel away from the reflector](frames/radio-signal.jpg)

The [waves leaving the antenna](../src/shaders/field.metal) pass behind the spacecraft where the metal would hide them. A ripple that started under the stylus is now big enough to surround the dish.

There are two sounds worth listening for. At **02:58** a faint rising whistle comes from [Voyager 1’s plasma measurements](https://science.nasa.gov/photojournal/voyager-captures-sounds-of-interstellar-space/). At **03:33** the audience finally hears [a voice from the Golden Record](https://science.nasa.gov/resource/sounds-of-mars-hello-from-the-children-of-planet-earth/).

The opening question was about getting a record up to speed. The last voice is why anyone would try.

---

[Production measurements](measurements.json) · [Explore the code](PROJECT.md) · [Credits](CREDITS.md)
