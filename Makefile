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

iphone: ## builds, signs and installs it on the iPhone; IPHONE.md says what to do the first time
	bash herramientas/iphone.sh instala

renueva: ## sets the Mac to renew it by itself
	bash herramientas/iphone.sh agente

olvida: ## stops the renewals
	bash herramientas/iphone.sh olvida

icono: ## paints the app's icon again
	swift build -c release && $(B)/baraja-cli icono iPhone/icono.svg -o $(ICONO)
.PHONY: app run test iphone renueva olvida icono
