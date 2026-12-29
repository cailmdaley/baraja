APP = Baraja.app
B = .build/release

app: ## builds Baraja.app
	swift build -c release
	rm -rf $(APP) && mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp $(B)/BarajaApp $(APP)/Contents/MacOS/Baraja
	cp -R $(B)/Baraja_Baraja.bundle $(APP)/Contents/Resources/
	cp Info.plist $(APP)/Contents/
	codesign -s - --force $(APP)

run: app ## builds and opens it
	open $(APP)

test:
	swift test
	swift build -c release && $(B)/baraja-cli revisa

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

.PHONY: app run test web mira publica
