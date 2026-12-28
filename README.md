# Baraja

A card game for learning Spanish. A card is a word, and a play is a sentence.

`make run` builds and opens the Mac app; `make test` runs the tests and checks every card. [ARTE.md](ARTE.md) says how to draw one.

- `Sources/Baraja`: the words, the pictures and the painter. No interface code, so a phone version can use it.
- `Sources/BarajaVista`: the card as a SwiftUI view.
- `Sources/BarajaApp`: the Mac app, an album of the first set.
- `Sources/baraja-cli`: draws pictures and cards to PNG, and checks the set.

The first set is painted like the Romanesque churches of the Catalan Pyrenees. Another set can have another painter.
