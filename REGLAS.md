# The rules

Magic: The Gathering, with one change: **a card is a word, a play is a sentence, and what you say happens.**

You have 20 life and a deck of 40 cards, 17 of them places. You draw seven. On your turn you untap your creatures and places, draw, go to one place, say as many sentences as you can pay for, and attack once. Whoever takes the other from 20 to 0 wins.

## Kinds of word, kinds of card

| Word | Card | You say | It works like |
|---|---|---|---|
| place | Lugar | *Voy al mar.* | a land |
| animal, person | Criatura | *Viene una loba. Veo un perro.* | a creature |
| thing | Objeto | *La niña tiene una espada. Tengo pan.* | an artifact (equipment or enters-the-battlefield permanent) |
| idea | Idea | *Hay fiesta. La loba tiene hambre.* | an enchantment, an aura, a sorcery |
| verb | Verbo | *La loba muerde al caballero.* | a sorcery with an actor (some are instant) |
| adjective with *ser* | Adjetivo — aura · ser | *El perro es negro.* | an aura |
| adjective with *estar* | Adjetivo — instantáneo · estar | *El caballero está muerto.* | an instant |
| adverb | Adverbio — aura | *El toro nunca ataca ni bloquea.* | an aura |
| interjection | Interjección — instantánea | *¡Adiós, caballero!* | an instant |
| question | Pregunta | *¿Dónde está la playa? ¿Qué tienes? ¿Quién ataca?* | a tutor, a discard, a tap-and-stun cantrip |

A verb needs an actor: an unstunned creature you control (*muerde*), or you (*leo un libro*, *pienso*). Non-creature instants print *instantáneo* or *instantánea* on their type line; creatures with flash (*gato*, *ladrón*, *ángel*, *pez*, *araña*) have *Destello*. All of them carry a golden star in your hand and in draft packs.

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
| *¿Quién ataca?* | 1 and white | tap that creature; it doesn't untap during its controller's next untap step | you draw a card |

Clues begin with one plain fact. Three understood in a row bring in comparisons, *la* and *el*, and clues that need each other; three more bring in *no*. Two missed in a row take a step back.

## Mana

Five colors, five parts of the world. A word has the color of the part it comes from.

| Color | World | Its words | What it does |
|---|---|---|---|
| white | el pueblo | people, family, work, houses, law, bread | many small creatures, healing, protection |
| blue | el mar | water, sky, travel, questions, books, sleep | drawing cards, flying, bouncing creatures |
| black | la noche | death, hunger, money owed, theft, fear | killing, stealing, coming back |
| red | el fuego | anger, love, music, parties, war | damage, speed, risk |
| green | el campo | animals, plants, food, growth | big creatures, growing, eating |

Things have no color. A place gives one mana of its color every turn, so any place word can be a basic land. The *baño* gives any color, which makes *¿Dónde está el baño?* the best question in the game.

Every color also has its own aura adjective: *blanco* grants vigilance (*vigilancia*), *azul* flying (*vuela*), *negro* fear (*amedrentar*), *rojo* first strike (*daña primero*), *verde* trample (*arrolla*).

## Going to a place and calling creatures

Going to a place is the sentence said most often, so it is never the same twice in a row. A match is a journey: each place is reached from the last one, alone or with a creature from the table, and the gap moves with the sentence. Two said without a mistake bring in the next kind; two missed in a row take a step back.

1. *Voy al mar. Ya estoy en el mar.*
2. *Vengo del pueblo y voy al mar. Salgo de la cueva… Vuelvo al mar. Voy a otro pueblo. Ya tengo dos pueblos.*
3. *La loba va al mar. La loba y el oso van… La loba y yo vamos… Voy al mar con la loba.*
4. *Ya no estoy en el pueblo: estoy en el mar. Paso por el campo y llego al mar. Voy al mar a nadar*, and not *a preparar la cena*.

Calling a creature varies the same way across fourteen programmatic templates — never repeating the last phrasing — reacting to your places, other creatures on the board, and second copies (*Veo un perro*, *Tengo otra loba*, *Sale un oso del bosque*, *El perro espera con el caballo*, *Planto un árbol*).

## The stack and graveyards

Both players have a visible graveyard (`Cementerio`) beside their library count; tap either pile to inspect its cards newest-first, and tap any card chip beside a spoken spell to read what it did.

Any sentence can be answered before it comes true by an instant or a flash creature, and that answer by another. The stack reads as an argument on the wall, and comes true from the last sentence back:

> *El caballero golpea a la loba.*
> *—Pero antes, la loba está fuerte.*
> *—¡No!*

If a sentence's target has left the table (or become too strong to eat) by the time it comes true, nothing happens (*No pasa nada: el caballero ya no está.*) and its cards go to the graveyard. *¡No!* targets any sentence on the stack, including another *¡No!*.

Modeled on Magic Arena, the game passes your main phase automatically when you have no legal play (no place left to play, no spell you can pay for, no legal attacker, and no equipment to attach) and stops for priority only when you hold a quick card you can pay for with a legal target:

- in response to a sentence on the stack,
- after attackers are declared and before blocks (for flash blockers, removal, bounce, or waking a tapped defender),
- after blockers are declared and before combat damage,
- at the end of your rival's turn (for flash creatures, instant draw, or end-of-turn removal).

A **Pass turn** (`>>`) button lets all remaining stops through for the rest of the rival's turn without skipping blocks. **Control total** (in the menu, off by default) stops at every window, including on top of your own sentences, for holding priority or bluffing.

## Attacking and keywords

As in Magic. Attackers tap. Each can be blocked by one creature or several, combat damage is dealt at once (with first strike first), and damage clears at end of turn. Instants and flash creatures can be cast both after attackers (before blocks) and after blocks (before damage).

Rules boxes use standard Spanish and English Magic: The Gathering templates and keywords, with italicized reminder text where helpful, while the spoken sentences on the wall stay natural Spanish and the flavor text carries Spanish literature:

- *Vuela* (Flying), *Daña primero* (First strike), *Prisa* (Haste), *Vigilancia* (Vigilance), *Arrolla* (Trample), *Destello* (Flash), *Toque mortal* (Deathtouch), *Vínculo vital* (Lifelink), *Alcance* (Reach), *Amedrentar* (Fear), *Defensor* (Defender), *Indestructible* (Indestructible).
- *Girar* / *Enderezar* (Tap / Untap), *Estímulo* (Kicker), *Equipar* (Equip), *Encanta a una criatura* (Enchant creature).

## Speaking well

- With help on, you pick each form that has to agree: *un* or *una*, *muerde* or *muerden*.
- **De memoria**: with the forms hidden, you say the whole sentence yourself. The first one each turn earns a drop of ink, which pays for one mana of any color.
- Get it wrong and you never lose the card. You are told what you said, or which word disagrees, and you try again.

## The draft

Eight players sit in a circle, and each opens a pack of fourteen cards ordered by rarity: one rare or mythic, three uncommons, and ten commons. Everyone keeps one and passes the rest, until the packs are empty; then twice more. With the forty-two cards you make a deck in Arena-style mana-cost columns with duplicates stacked together: 22 to 25 of them, and places up to forty. You play it against one of the other seven, who chose theirs by how much each card helps to win and by the colors they already had.

## Difficulty

Four rival tiers are available before any match (`fácil`, `normal`, `difícil`, `maestro`) and stay sticky once picked (defaulting to `maestro` if you told Baraja you play Magic):

- **`fácil` / `normal`**: randomly overlook 50% / 25% of cards in hand, attackers, and blockers each turn.
- **`difícil`**: forgets nothing; uses fast one-turn lookahead and heuristic combat.
- **`maestro`**: searches full Main 1 → Attack → Main 2 turn sequences, solves exact blocking (including combat-trick ambushes), simulates the opponent's crackback on the following turn, and plays against one of the top-drafted decks at the table in Draft or a curved 40-card deck in Constructed/Quick Play — without ever peeking at hidden cards.

- **A word you have never cast in a match** stays completely readable. Browse packs freely, hear the words, read the rules, and draft them without penalty. Casting a card in a match graduates it into future drafts' recall pool.
- **A word you have cast in a match** returns in later drafts through three stages as your memory strengthens, each with a second try on a guided hint and the same stake — miss twice and the card still arrives, **worn** (+1 mana until said three times in matches without a mistake):
  1. **Recognition (listening or reading):** With sound on, hear the word with plaster over its picture and title, and pick the matching card out of four; with sound off (or when you tap *"Show the Spanish word"*), read its Spanish name and pick the matching card.
  2. **Word production:** Picture visible, name rubbed out — type the Spanish word (article and accents included), or tap the optional Spanish mic button to speak it.
  3. **Living grammar in context:** The name returns and a short phrase blanks out an inflected form — plural with article (*el pez → los peces*), conjugated verb (*La loba muerde*, *Los perros duermen*), or *ser*/*estar* with gender and number agreement (*Las lobas están muertas*).
- **Spaced repetition:** Passing a check rests the word until you may be forgetting it (hours at first, then days, then weeks).
- **As the pack leaves**, up to three other due words you have played turn over as quick flashcards across listening, reading, and picture recall, at most once per draft. Nothing hangs on the answer but when you will see the word again.

A first draft uses 43 words across all five colors. Later drafts prioritize due words you have played and drip in only a small share of unseen words (~6 once you have played 30+ words) so your review queue stays focused. Sound is never needed. You can reset word memory anytime from `?` without losing your matches or collection.

## Collection, decks, and statistics

Every card you draft joins your collection (`Mi colección` in the album), keeping track of fresh copies and worn copies (each restored after three clean casts in matches). From **Mazos**, you can build and save 40-card decks (22 to 25 spells, up to four copies of any card you own, plus 15 to 18 auto-proportioned places) or have Baraja suggest the strongest two-color build from your pool, then play them against any rival tier. Fresh copies enter constructed decks before worn ones, and restoring a worn copy automatically updates every deck that uses it.

**Datos** tracks your play and your Spanish in the style of 17Lands:

- **Resumen**: overall match record, win/loss streak, rival-tier breakdown, and two-color pair win rates.
- **Cartas**: sortable, filterable card ratings pairing the 20,000-match simulated impact (`Sim`) with your personal `GIH WR`, `IWD` (`GIH WR − GND WR`), `GP`, `GP WR`, cast rate, `ALSA` (Average Last Seen At, accounting for wheeled packs), and `ATA` (Average Taken At).
- **Drafts**: a pick-by-pick draft viewer (`P1P1`–`P3P14`) showing every pack you opened, your pick, what the draft bot preferred, which cards from picks 1–6 wheeled back eight picks later, and your final 23-card deck.
- **Español**: your three-stage recall funnel across all 85 draftable words, per-stage accuracy, clue and journey levels, words due in your next draft, and your hardest words.

## Rarity and power

Rarity follows how often a word is said, all its forms together, in film and television subtitles: common words are common (the first 1,000), then uncommon (to 3,000), rare (to 9,000) and mythic (beyond).

Power follows rarity because costs are set by playing. `baraja-cli simula` builds random two-color decks, has the computer play both sides, and measures how many points each card adds to the chance of winning when it is drawn. Over the last 20,000 matches:

| | common | uncommon | rare | mythic |
|---|---|---|---|---|
| points added when drawn, on average | 2.8 | 4.1 | 8.6 | 13.4 |

Every pair of colors wins between 47 and 54 percent, whoever starts wins 53.8 percent, and a match lasts about 10.4 turns each. A rival without *dos*, *siempre* and *si* loses 57 percent of the time, which is what grammar is worth. The computer is a simple player: it undervalues tricks, *no*, and anything that pays off late, so trust the numbers for creatures and spells that act at once, and your own matches for the rest.
