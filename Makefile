APP = Baraja.app
B = .build/release

app: ## builds Baraja.app
	swift build -c release
	rm -rf $(APP) && mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp $(B)/BarajaApp $(APP)/Contents/MacOS/Baraja
	cp -R $(B)/Baraja_Baraja.bundle $(B)/Baraja_BarajaVista.bundle $(APP)/Contents/Resources/
	cp Info.plist $(APP)/Contents/
	codesign -s - --force $(APP)

run: app ## builds and opens it
	open $(APP)

test:
	swift test
	swift build -c release && $(B)/baraja-cli revisa
.PHONY: app run test
