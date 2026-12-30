# How Baraja is put together

```
 words        Datos/, Cartas/*.json     what the language is: forms, gender, frequency, meaning
 pictures     Cartas/*.svg + Pintura/   a small drawing dialect, and a painter for each set
 quotations   Datos/biblioteca.json     public-domain books, and a tool that finds and checks lines
 grammar      Lengua/                   plays into Spanish, exactly; no language model
 rules        Reglas/                   the match as a value: who must decide what, and what happens
 computer     Reglas/Rival, Simulacion  a player, and thousands of matches to set the costs by
 draft        Reglas/Draft              packs, the other seven players, decks; which words are in play
 analytics    Memoria, Estadisticas     forgetting curves, collection decks (`MazoGuardado`), 17Lands stats
 screens      BarajaVista/              cards, album, collection decks, draft, match, 17Lands stats; Mac and iPhone
```

`Sources/Baraja` holds everything above the screens and has no interface code. Three choices shape the rest.

**The grammar is a program, not a model.** Every sentence that can be said in a match comes from a legal play, so the game can write it exactly, list its forms, and explain a mistake by comparing two forms. A language model belongs where the talk is open: in the towns between matches, later. It never decides what a card does.

Going to a place is the exception to one play, one sentence: `Lengua.viaje` picks among about fifteen ways of saying it, by the player's level (`Memoria.nivelDeViaje`) and what is on the table. The rules know nothing of it.

**A card is data.** `Cartas/loba.json` says what the word is and what it does in a vocabulary of about thirty effects (`Reglas/Efecto.swift`); `loba.svg` is its picture. New code is needed only when a word does something no word did before.

**The match is a value.** `Partida` can be copied, replayed from a seed, and stepped by a person or the computer through the same door. The simulator, the tests and the screens all use it as it is.

## Every Spanish word

A word's class gives its card type, its meaning gives its color, its frequency gives its rarity, and its family gives its rule. A family is a pattern of effects that words of like meaning share, with the cost and the numbers left open.

| Family | Words | What they do |
|---|---|---|
| hurt | golpear, morder, matar, quemar, disparar | the actor's strength, or a number, as damage |
| eat | comer, beber, tragar | something weaker disappears and the eater grows |
| give | dar, prestar, regalar, vender | something of one creature or player goes to another |
| take | robar, quitar, coger, ganar | the same, the other way |
| come and go | ir, venir, volver, salir, huir, caer | to and from the table, the hand, the graveyard |
| see and know | ver, buscar, leer, pensar, aprender | looking at cards and drawing them |
| say | llamar, gritar, contar, mentir, cantar | creatures come, or are frightened, or fall asleep |
| make | hacer, construir, pintar, plantar, cocinar | new creatures and things |
| change | crecer, abrir, cerrar, romper, convertir | what is on the table becomes something else |
| feel | querer, odiar, temer, reír, llorar | two creatures are bound, or forced, or freed |
| rest | dormir, esperar, morir, vivir, quedar | awake and asleep, alive and dead |
| help | ayudar, curar, cuidar, proteger | damage undone or prevented |
| trade | pagar, comprar, trabajar, jugar | mana, life and cards for one another |

Creatures take their size and their verb from what they are (a bird flies, a spider poisons). Things divide into weapons, clothes, food, tools, containers, vehicles, money and paper. Ideas divide into feelings a creature *has* (*tener hambre, miedo, sueño*), events that *are* (*hay fiesta*), and weather. Adjectives divide by *ser* and *estar*, and the ones that change meaning between them (*ser listo*, clever; *estar listo*, ready) are cards with two halves.

Eighty words drawn at random from the 20,000 most frequent: twelve were names or English, six were grammar, and 56 of the other 62 fell into a kind of card above. The six that didn't (*fase, década, costo, coincidir, apelar, condicional*) need a card designed by hand.

Common verbs grow rarer cards out of their idioms, which are rarer than they are: *dar* is common, *dar a luz* (to give birth) isn't, and since *criatura* means both creature and baby, it brings one.

## Beyond vocabulary

Grammar arrives by sets, as Magic's keywords do. Each set has its own piece of grammar, its own place and its own painter.

| Set | Grammar | What it does in play | Painted like |
|---|---|---|---|
| 1. Románico | present; ser and estar; gender and number; si, siempre, dos | this set | the churches of the Catalan Pyrenees |
| 2. | reflexives and pronouns; commands | *se muerde* bites itself, *se muerden* fight; *¡Ven!* borrows a rival's creature | painted tiles |
| 3. | the pasts | *mordió* once, *mordía* every turn; cards that look at what has happened | the Spanish playing-card deck |
| 4. | future and conditional | *vendrá* costs less and comes later | Gaudí's broken-tile mosaic |
| 5. | subjunctive | *¡Que venga un dragón!* wishes; *ojalá* leaves it to luck | Mexican broadsides |

Around the matches, later: a map of the Spanish-speaking world kept for weeks, where winning moves something and towns are places to talk.

## The guide

`Guia` explains the game. The app asks once whether you have played Magic (`BienvenidaView`; the ? in the album asks again), and each `Leccion` has a text for either answer. A lesson is a condition on the match or the draft: it shows the first time the condition holds, in any match, and is learned when you tap it away or do what it says. The first match (`Encuentro(guiado:)`) is an ordinary one with simple decks, a rival with ten lives, and a deal chosen with `baraja-cli guiado` for what comes up in it. After changing its cards or the rules, run that again and choose another deal if need be.

## Memory

A picture shows how well its word is remembered. Freshly learned it is a restored fresco; as it slips away, the plaster falls (`Arte.pinta(desgaste:)`). Packs favor due played words three to one over settled words.

`Memoria` keeps a forgetting curve for each word and for each kind of answer about it. Casting a card in a match (`jugada`) graduates it into draft recall; browsing packs does not. Each graduated word progresses across three draft stages (`Etapa`): Stage 1 listening/reading recognition (`reconoce`), Stage 2 word production (`palabra`), and Stage 3 inflected grammar in context (`forma`), sharing one spaced-repetition interval (`reto`) so a word stays fresh for the rest of a sitting once answered. Getting an article right in a match or flipping a passing-pack card (`repaso`) stays separate from the draft recall curve. A word is due when its chance of remembering falls below 0.9.

A worn copy is a card of its own to the rules: `Catalogo(cartas, mazos:)` makes `loba*`, one mana dearer, for the decks that hold one. What the player owns is in `coleccion.json`, each copy with its wear.
