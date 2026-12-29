# Baraja

A card game for learning Spanish, for one player. A card is a word, a play is a sentence, and what you say happens.

**[See the cards and the rules](https://cailmdaley.github.io/baraja/)**, in Spanish or English.

[![Four cards, Perro, Negro, Morder and Caballero, and the sentence they make: El perro negro muerde al caballero.](web/portada.jpg)](https://cailmdaley.github.io/baraja/)

It plays like Magic: The Gathering. Nouns are creatures, places and things, verbs are spells that need somebody to do them, and adjectives stick to creatures and agree with them. *Dos*, *siempre* and *si* are always at hand beside the deck. The game writes every sentence itself from the play you make, with a grammar and no language model.

The cards are drawn in code, in the manner of the Romanesque wall paintings of the Catalan Pyrenees. Their costs come from thousands of matches that the computer plays against itself.

There are 103 cards and an app for the Mac and the iPhone, with an album, drafting, and matches with a full Magic-style stack.

If something in the Spanish sounds wrong, please [say so](https://github.com/cailmdaley/baraja/issues).

## Building it

It needs a Mac with Xcode 16 or later. The website also needs `brew install libavif`.

    make run       # the Mac app
    make iphone    # the iPhone app, on your phone; see IPHONE.md
    make voz       # the spoken Spanish, on a Mac that has its files; see VOZ.md
    make test      # the tests, and a check of every card
    make web       # the website, into out/web
    make mira      # serves it at http://localhost:8017/
    make publica   # builds it and publishes it to GitHub Pages

`.build/release/baraja-cli partida 7` tells a whole match in Spanish. Run `baraja-cli` alone for the other commands.

## Where things are

- `Sources/Baraja`: the words, the pictures, the painter, the grammar and the rules. It has no interface code.
- `Sources/Baraja/Cartas`: the cards. Each is a `.json` for the word and a `.svg` for the picture.
- `Sources/BarajaVista`: the card, the album and the match as SwiftUI views.
- `Sources/BarajaApp`: the Mac app.
- `iPhone`: the iPhone app and its Xcode project.
- `Sources/baraja-cli`: draws cards, checks them, plays and simulates matches, and makes the website's pictures and data.
- `web`: the website, in plain HTML, CSS and JavaScript. `historias.json` holds the stories behind the quotations in Spanish; the English ones are on the cards.

[REGLAS.md](REGLAS.md) has the rules, [ARQUITECTURA.md](ARQUITECTURA.md) how it is put together and where it is going, and [ARTE.md](ARTE.md) how to draw a card.

The lettering on the website is Almendra, by Ana Sanfelippo, and Alegreya, by Juan Pablo del Peral, both under the SIL Open Font License (`web/letras`).
