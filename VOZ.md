# The voices

`Taller.di(text, who)` says any text. `who` is a `Papel`, the job of what is being said, and each job has its reader:

| `Papel` | What | Reader | File |
|---|---|---|---|
| `.palabra`, when nothing is given | a word or one of its forms | Lu | `lu1` |
| `.rival` | everything the rival says in a match, and its clues | Tux | `tux2` |
| `.dicho` | the proverb or quotation on a card | Antonio Redondo | `redondo2` |
| `.jugador` | the player's own sentences | Lola | `lola` |
| `.regla` | what a card does, and how a match ended | Lola | `lola` |

To give a job to another reader, change `Papel.lector` and the list in `make voz`.

`Sources/BarajaVista/Voz/` does the talking: a recording if `Voces/dichos/` has one, otherwise a sentence made on the spot by Kyutai's pocket-tts on Core ML (`Locutora`), otherwise, while the model loads or is missing, the system's best voice from Spain. One model speaks for all four. A reader is three megabytes in the model's memory, copied in before each sentence, which takes about a millisecond. The text is the seed, so the same sentence always sounds the same. Words said alone are always played from recordings. Where a reading comes out wrong, `Voces/semillas.tsv` (in Git) gives another seed for that reader and that text.

Sound is an extra. Everything slow happens on the voice's own queue, nothing waits for it, and what fails is silent. `Taller.sonido` turns it on and off and is remembered; turning it off cuts off whatever is being said. `Taller.callado` silences one run without touching that choice, as `BARAJA_CALLADO=1` does. When either is silent at launch, the model isn't loaded.

`make voz` puts the model and the four readers in `Sources/BarajaVista/Voces/`, which Git ignores and the build copies into both apps, 130 MB in all. They come from `~/Library/Application Support/Baraja/voz/`, on Cail's Mac. Without them everything builds, and the system's voice does all the jobs.

- `modelo/` (106 MB) is `lang/es` and `mimi_decoder` of [singgihnn/pocket-tts-coreml](https://huggingface.co/singgihnn/pocket-tts-coreml), plus `silencio.f32`, one frame of coded silence taken from the model's own output.
- `voces/*.voz` (3 MB each) is what a reader leaves in the model's memory. `baraja-cli voz vectores ref.f16 --modelo … -o x.voz` makes one from the vectors `herramientas/voz/ref.py` writes, and `herramientas/voz/kv.py` makes one from a voice of Kyutai's own.
- `dichos/` (13 MB) is every single word, recorded by `baraja-cli voz graba` as part of `make voz`, so that the phone plays exactly what was checked on the Mac. `indice.json` maps each text to its file. *Leéis*, which Lu can't say, is said by the Mac's Mónica.

`baraja-cli voz lineas file --modelo … --voz … -o folder` writes one WAV per line, exactly as the game would say it, and never plays sound. `herramientas/voz/` measures them: `mide.py` counts wrong words with Whisper, `acento.py` how far apart *s* and *z* are, with `lineas.txt` and `pares.txt`. They run from `~/.cache/baraja`, with a Python that has `mlx_audio`, `onnxruntime` and `soundfile`.

## Words that come out wrong

A word said alone is what a learner copies, so each one is checked. After adding cards, run this from the repository, with that Python:

    PYTHONDONTWRITEBYTECODE=1 python herramientas/voz/semillas.py lu1

It listens to every text of `baraja-cli voz palabras` as the game says it now. `juez.py` decides: Whisper writes down what it hears, and the text also stands against the common words one sound away from it, because Whisper guesses at short words and favors common ones (it hears *muerte* for a good *muerde*). A text that fails is tried with twelve other seeds, up to forty-eight if none of those will do, and the best goes into the table. It ends with the names of those that no seed got right. `semillas.py tux2 file` does the same for the lines of a file.

Recordings of one's own go in `~/Library/Application Support/Baraja/voces-propias/`. Nothing reads that folder or copies from it.

## Whose it is

Pocket TTS and its Core ML conversion are CC BY 4.0: credit Kyutai and say it was converted. Kyutai forbids imitating a person's voice without consent. Lola is the voice Kyutai publishes with the Spanish model. The other three come from LibriVox recordings, given to the public domain: `lu1` from Lu's *A la sombra de un roble*, `redondo2` from Antonio Redondo's *El aprendiz de conspirador*, `tux2` from Tux's *El capitán Veneno*. Kyutai keeps its own voice encoder behind a form; `ref.py` uses the copy published with the conversion.
