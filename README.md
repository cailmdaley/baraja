# Baraja

A card game for learning Spanish. A card is a word, and a play is a sentence.

`make run` builds and opens the Mac app; `make test` runs the tests and checks every card; `make iphone` puts it on the iPhone ([IPHONE.md](IPHONE.md)). [ARTE.md](ARTE.md) says how to draw one.

- `Sources/Baraja`: the words, the pictures and the painter. No interface code.
- `Sources/BarajaVista`: the card as a SwiftUI view.
- `Sources/BarajaApp`: the Mac app, an album of the first set.
- `iPhone`: the iPhone app and its Xcode project. The app itself is a few lines; the album for the phone is in `BarajaVista`.
- `Sources/baraja-cli`: draws pictures and cards to PNG, and checks the set.

The first set is painted like the Romanesque churches of the Catalan Pyrenees. Another set can have another painter.
