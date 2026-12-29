APP = Baraja.app
B = .build/release
ICONO = iPhone/App/Assets.xcassets/AppIcon.appiconset/icono.png

app: ## builds Baraja.app
	swift build -c release
	rm -rf $(APP) && mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp $(B)/BarajaApp $(APP)/Contents/MacOS/Baraja
	cp -R $(B)/Baraja_Baraja.bundle $(B)/Baraja_BarajaVista.bundle $(APP)/Contents/Resources/
	cp Info.plist $(APP)/Contents/
	mkdir -p $(B)/icono.iconset
	for n in 16 32 128 256 512; do sips -z $$n $$n $(ICONO) --out $(B)/icono.iconset/icon_$${n}x$$n.png; sips -z $$((n*2)) $$((n*2)) $(ICONO) --out $(B)/icono.iconset/icon_$${n}x$$n@2x.png; done >/dev/null
	iconutil -c icns $(B)/icono.iconset -o $(APP)/Contents/Resources/icono.icns
	codesign -s - --force $(APP)

run: app ## builds and opens it
	open $(APP)

test:
	swift test
	swift build -c release && $(B)/baraja-cli revisa

CASA_VOZ = $(HOME)/Library/Application Support/Baraja/voz

voz: ## puts the model and the four voices where the build picks them up; VOZ.md
	mkdir -p Sources/BarajaVista/Voces/voces
	cp -Rc "$(CASA_VOZ)/modelo" Sources/BarajaVista/Voces/
	for v in lu1 tux2 redondo2 lola; do cp -c "$(CASA_VOZ)/voces/$$v.voz" Sources/BarajaVista/Voces/voces/; done
	swift build -c release
	rm -rf Sources/BarajaVista/Voces/dichos
	$(B)/baraja-cli voz graba --voz Sources/BarajaVista/Voces/voces/lu1.voz -o Sources/BarajaVista/Voces/dichos
	# The one word Lu can't say. The Mac says it, into the file.
	say -v Mónica -r 150 -o Sources/BarajaVista/Voces/dichos/leeis.aiff leéis
	afconvert -f m4af -d aac@24000 Sources/BarajaVista/Voces/dichos/leeis.aiff Sources/BarajaVista/Voces/dichos/$$(python3 -c 'import json; print(json.load(open("Sources/BarajaVista/Voces/dichos/indice.json"))["leéis"])')
	rm Sources/BarajaVista/Voces/dichos/leeis.aiff

W = out/web

web: ## builds the site into out/web
	swift build -c release
	mkdir -p $(W)/_/letras && touch $(W)/.nojekyll
	$(B)/baraja-cli web -o $(W)
	cp web/estilo.css web/baraja.js web/icono.svg web/icono.png web/portada.jpg $(W)/_/
	cp web/letras/* $(W)/_/letras/

mira: ## serves out/web at http://localhost:8017/
	python3 -m http.server 8017 -d $(W)

publica: web ## publishes it: gh-pages is always one commit, without history
	rm -rf $(W)/.git
	git -C $(W) init -q -b gh-pages
	git -C $(W) add -A
	git -C $(W) commit -q -m "The site, built from $$(git rev-parse --short HEAD)"
	git -C $(W) push -f $$(git remote get-url origin) gh-pages
	rm -rf $(W)/.git

iphone: ## builds, signs and installs it on the iPhone; IPHONE.md says what to do the first time
	bash herramientas/iphone.sh instala

renueva: ## sets the Mac to renew it by itself
	bash herramientas/iphone.sh agente

olvida: ## stops the renewals
	bash herramientas/iphone.sh olvida

icono: ## paints the app's icon again
	swift build -c release && $(B)/baraja-cli icono iPhone/icono.svg -o $(ICONO)

.PHONY: app run test voz web mira publica iphone renueva olvida icono
