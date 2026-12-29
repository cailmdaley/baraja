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
VOZ ?= lu1
CASA_VOZ = $(HOME)/Library/Application Support/Baraja/voz

voz: ## puts the voice's model and the voice called $(VOZ) where the build picks them up; VOZ.md
	cp -Rc "$(CASA_VOZ)/modelo" Sources/BarajaVista/Voces/
	cp "$(CASA_VOZ)/voces/$(VOZ).voz" Sources/BarajaVista/Voces/voz.voz
.PHONY: app run test voz
