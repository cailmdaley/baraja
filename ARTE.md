# Drawing a card

One card is two files in `Sources/Baraja/Cartas/`: `<lema>.json` (the word) and `<lema>.svg` (its picture).
Every noun gets its own picture, and the picture should let you guess the word.

    swift build -c release
    .build/release/baraja-cli arte perro -o out/perro.png     # look at the picture
    .build/release/baraja-cli fases perro                     # look at its motion
    .build/release/baraja-cli cartas perro                    # look at the card
    .build/release/baraja-cli revisa                          # check every card

Draw only shapes. The painter adds the unsteady outline, a shade and a light on each shape, brush texture, and worn plaster.

## The dialect

The canvas is 400 × 300, y down. The top level is `<g id="fondo">` (the wall) and `<g id="figura">` (what stands in front of it; the app moves the two apart when the card tilts).

- Shapes: `path circle ellipse rect polygon polyline line`, and `g` with `transform="translate() rotate() scale()"`.
- `fill` and `stroke` name a pigment: `tinta negro blanco yeso gris piedra rojo granate rosa carne ocre amarillo pardo tierra azul celeste noche verde oliva`. Without a `stroke`, a shape gets a dark outline 3.2 wide; `stroke="none"` removes it.
- `patron` brushes a texture inside a shape: `pelo escamas plumas pliegues rayas agua ladrillo puntos`, with `tono` (its pigment) and `paso` (its spacing).
- `perlas="amarillo" perla="3"` strings dots along a path.
- `sombra="0"` turns off a shape's shading.
- `<banda y="90" h="100" fill="ocre"/>` is a zone of color across the wall. Three or four of them make a Romanesque background.
- `<ojo x="" y="" r="" mira="0.6 -0.3" iris="amarillo"/>` is the staring eye; `mira` is where it looks.
- `mueve="dx dy giro cx cy [fase]"` swings a shape or group once per loop, by that much, about `cx cy`. Verbs should move most.
  Each run of shapes that swing together is painted once, as a piece of a paper puppet (`Arte.figurillas`), and the screen moves the pieces.

## What works

Big, frontal or in profile, filling the frame. Strong silhouettes against a band of a different color. Hands and faces large and simple.
Put the far legs of an animal in a darker pigment. Keep background objects away from the figure, where they read as extra limbs.

## Words and flavor

- `rango` counts all forms of the word together, against `Datos/frecuencia.txt`; rarity follows from it.
- Flavor text is real Spanish with a real source, checked against the text itself. If it is invented or doubtful, `fuente` says so.
