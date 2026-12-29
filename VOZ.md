# The voice

`Taller.di` says any text. `Sources/BarajaVista/Voz/` does it: a recording if `Voces/dichos/` has one, otherwise a sentence made on the spot by Kyutai's pocket-tts on Core ML (`Locutora`), otherwise, while the model loads or is missing, the system's best voice from Spain.

`make voz` puts the model and a voice in `Sources/BarajaVista/Voces/`, which Git ignores and the build copies into the app. `make voz VOZ=redondo2` or `VOZ=tux2` changes the voice; the default is `lu1`. They come from `~/Library/Application Support/Baraja/voz/`, on Cail's Mac.

- `modelo/` (106 MB) is `lang/es` and `mimi_decoder` of [singgihnn/pocket-tts-coreml](https://huggingface.co/singgihnn/pocket-tts-coreml), plus `silencio.f32`, one frame of coded silence taken from the model's own output.
- `voces/*.voz` (3 MB each) is what a voice leaves in the model's memory. `baraja-cli voz vectores ref.f16 --modelo … -o x.voz` makes one from the vectors `herramientas/voz/ref.py` writes.
- `dichos/indice.json` maps a card's exact text to its file. Without it, cards are spoken by the model too.

`baraja-cli voz lineas file --modelo … --voz … -o folder` writes one WAV per line and never plays sound. `herramientas/voz/` measures them: `mide.py` counts wrong words with Whisper, `acento.py` how far apart *s* and *z* are, with `lineas.txt` and `pares.txt`. They run from `~/.cache/baraja`, with a Python that has `mlx_audio`, `onnxruntime` and `soundfile`.

Recordings of one's own go in `~/Library/Application Support/Baraja/voces-propias/`. Nothing reads that folder or copies from it.

## Whose it is

Pocket TTS and its Core ML conversion are CC BY 4.0: credit Kyutai and say it was converted. Kyutai forbids imitating a person's voice without consent. The voices come from LibriVox recordings, given to the public domain: `lu1` from Lu's *A la sombra de un roble*, `redondo2` from Antonio Redondo's *El aprendiz de conspirador*, `tux2` from Tux's *El capitán Veneno*. Kyutai keeps its own voice encoder behind a form; `ref.py` uses the copy published with the conversion.
