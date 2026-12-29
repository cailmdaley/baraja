# The rules

Magic: The Gathering, with one change: **a card is a word, a play is a sentence, and what you say happens.**

You have 20 lives and a deck of 40 cards, 17 of them places. You draw seven. On your turn you rest your creatures, draw, go to one place, say as many sentences as you can pay for, and attack once. Whoever takes the other from 20 to 0 wins.

## Kinds of word, kinds of card

| Word | Card | You say | It works like |
|---|---|---|---|
| place | Lugar | *Voy al mar.* | a land |
| animal, person | Criatura | *Viene una loba.* | a creature |
| thing | Objeto | *La niña tiene una espada.* | an artifact, equipment |
| idea | Idea | *Hay fiesta. La loba tiene hambre.* | an enchantment, a sorcery |
| verb | Verbo | *La loba muerde al caballero.* | a sorcery with an actor (some are instant) |
| adjective with *ser* | Adjetivo | *El perro es negro.* | an aura: for good |
| adjective with *estar* | Adjetivo | *El caballero está muerto.* | an instant: this turn's state, though death lasts |
| adverb | Adverbio | *El toro nunca ataca ni bloquea.* | an aura |
| interjection | Interjección | *¡Adiós, caballero!* | an instant |
| question | Pregunta | *¿Dónde está la playa? ¿Qué tienes? ¿Quién ataca?* | a search, a discard, a creature put to sleep |

A verb needs an actor: a creature of yours that is awake (*muerde*), or you (*leo un libro*, *pienso*). Non-creature instants print *instantáneo* or *instantánea* on their type line; creatures with flash (*gato*, *ladrón*, *ángel*, *pez*, *araña*) say *Viene al instante (en cualquier momento)*. All of them carry a golden star in your hand.

## Grammar is not in the deck

Nouns, verbs and adjectives have no end, so they are cards. The small words are few, and you always have them. They lie beside the deck, and any sentence can use them for mana:

- ***dos***: pay double and 3 more, and it happens twice. *Vienen dos perros. La loba muerde dos veces.*
- ***siempre***: 3 more, and the verb repeats every turn. If its victim dies, it finds another.
- ***si***: choose a rival creature; the rest of the sentence waits until it attacks, and then you draw a card. *Si el caballero ataca, la loba lo muerde.*

Your rival hears a sentence with *si*, but its nouns are worn away: *Si ▒▒▒ ataca, ▒▒▒ lo muerde.* The *lo* still says the creature is masculine.

A sentence with three words of yours in it (cards and small words both count) draws a card.

## Questions

A question is answered in clues, and the answer is only worth something if you understand it. The rival describes one card among a few, truthfully and so that it can be no other: *Es un animal. Está entre el árbol y la niña. No vuela. Es más fuerte que la loba.* You tap the one it means.

| You ask | Cost | If you understand | In any case |
|---|---|---|---|
| *¿Dónde está la playa?* | 2 and blue | the card you asked for comes from your deck to your hand | you keep the card you tapped |
| *¿Qué tienes?* | 1 and black | the rival discards that card | you draw a card |
| *¿Quién ataca?* | 1 and white | that creature sleeps through its next turn | you draw a card |

Clues begin with one plain fact. Three understood in a row bring in comparisons, *la* and *el*, and clues that need each other; three more bring in *no*. Two missed in a row take a step back.

## Mana

Five colors, five parts of the world. A word has the color of the part it comes from.

| Color | World | Its words | What it does |
|---|---|---|---|
| white | el pueblo | people, family, work, houses, law, bread | many small creatures, healing, protection |
| blue | el mar | water, sky, travel, questions, books, sleep | drawing cards, flying, sending things home |
| black | la noche | death, hunger, money owed, theft, fear | killing, stealing, coming back |
| red | el fuego | anger, love, music, parties, war | damage, speed, risk |
| green | el campo | animals, plants, food, growth | big creatures, growing, eating |

Things have no color. A place gives one mana of its color every turn, so any place word can be a basic land. The *baño* gives any color, which makes *¿Dónde está el baño?* the best question in the game.

Every color also has its own adjective: *blanco* keeps watch, *azul* flies, *negro* frightens, *rojo* strikes first, *verde* tramples.

## Going to a place

It is the sentence said most often, so it is never the same twice in a row. A match is a journey: each place is reached from the last one, alone or with a creature from the table, and the gap moves with the sentence. Two said without a mistake bring in the next kind; two missed in a row take a step back.

1. *Voy al mar. Ya estoy en el mar.*
2. *Vengo del pueblo y voy al mar. Salgo de la cueva… Vuelvo al mar. Voy a otro pueblo. Ya tengo dos pueblos.*
3. *La loba va al mar. La loba y el oso van… La loba y yo vamos… Voy al mar con la loba.*
4. *Ya no estoy en el pueblo: estoy en el mar. Paso por el campo y llego al mar. Voy al mar a nadar*, and not *a preparar la cena*.

## The stack

Any sentence can be answered before it comes true by an instant or a flash creature, and that answer by another. The stack reads as an argument on the wall, and comes true from the last sentence back:

> *El caballero golpea a la loba.*
> *—Pero antes, la loba está fuerte.*
> *—¡No!*

If a sentence's target has left the table (or become too strong to eat) by the time it comes true, nothing happens (*No pasa nada: el caballero ya no está.*) and its cards go to the graveyard. *¡No!* targets any sentence on the stack, including another *¡No!*.

Modeled on Magic Arena, the game stops only when you hold a quick card you can pay for with a legal target:

- in response to a sentence on the stack,
- after attackers are declared and before blocks (for flash blockers, removal, bounce, or waking a tapped defender),
- after blockers are declared and before combat damage,
- at the end of your rival's turn (for flash creatures, instant draw, or end-of-turn removal).

A **Pass turn** (`>>`) button lets all remaining stops through for the rest of the rival's turn without skipping blocks. **Control total** (in the menu, off by default) stops at every window, including on top of your own sentences, for holding priority or bluffing.

## Attacking

As in Magic. Attackers tire. Each can be blocked by one creature or several, damage is dealt at once, and it heals at the end of the turn. Quick cards can be played both after attackers (before blocks) and after blocks (before damage).

What creatures can do, on the card, is a verb in the present: *vuela* (flying), *golpea primero* (first strike), *es rápido* (haste), *vigila* (vigilance), *arrolla* (trample), *se escurre* (can't be blocked), *bebe sangre* (lifelink), *mata a toda criatura a la que hace daño* (deathtouch), *viene al instante* (flash).

The rules on the cards are worded as Magic words them, and each mechanic always says the same: *cuando viene* (when it comes into play), *cuando hace daño a tu rival* (when it deals damage to your opponent), *este turno*, *robas una carta*. The flavor text is where the words vary.

## Speaking well

- With help on, you pick each form that has to agree: *un* or *una*, *muerde* or *muerden*.
- **De memoria**: with the forms hidden, you say the whole sentence yourself. The first one each turn earns a drop of ink, which pays for one mana of any color.
- Get it wrong and you never lose the card. You are told what you said, or which word disagrees, and you try again.

## The draft

Eight players sit in a circle, and each opens a pack of fourteen cards: ten common, three uncommon, one rare or mythic. Everyone keeps one and passes the rest, until the packs are empty; then twice more. With the forty-two cards you make a deck: 22 to 25 of them, and places up to forty. You play it against one of the other seven, who chose theirs by how much each card helps to win and by the colors they already had.

- **A word you have never met** has its name on. Open the card to see it, hear it and read what it does.
- **A word you have met** has lost its name. To take the card you write the word: a noun with its article, accents and all. A first mistake gets a hint. After a second, the card is still yours, but it arrives **worn**: its picture has crumbled, part of its text is gone, and it costs one more mana. Say it three times in matches without a mistake and it is restored, from the next match on.
- **A word you have just written** isn't asked for again until you may be forgetting it: hours at first, then days, then weeks.
- **As the pack leaves**, up to three of its other words turn over. Think of each, look, and say whether you knew it. Nothing hangs on the answer but when you will see it again.

A first draft uses about half of the set. Later ones mix the words you know, those you are about to forget most of all, with a few new ones. Sound is never needed.

## Rarity and power

Rarity follows how often a word is said, all its forms together, in film and television subtitles: common words are common (the first 1,000), then uncommon (to 3,000), rare (to 9,000) and mythic (beyond).

Power follows rarity because costs are set by playing. `baraja-cli simula` builds random two-color decks, has the computer play both sides, and measures how many points each card adds to the chance of winning when it is drawn. Over the last 20,000 matches:

| | common | uncommon | rare | mythic |
|---|---|---|---|---|
| points added when drawn, on average | 2.8 | 4.1 | 8.6 | 13.4 |

Every pair of colors wins between 47 and 54 percent, whoever starts wins 53.8 percent, and a match lasts about 10.4 turns each. A rival without *dos*, *siempre* and *si* loses 57 percent of the time, which is what grammar is worth. The computer is a simple player: it undervalues tricks, *no*, and anything that pays off late, so trust the numbers for creatures and spells that act at once, and your own matches for the rest.
