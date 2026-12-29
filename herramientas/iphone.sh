#!/bin/bash
# Puts Baraja on the iPhone and keeps it alive there. IPHONE.md says what each order is for.
#
#   iphone.sh instala   builds this checkout, signs it and installs it
#   iphone.sh renueva   installs the last version again with a fresh signature, if it is time and the phone is near
#   iphone.sh agente    sets launchd to try `renueva` every two hours
#   iphone.sh olvida    removes that
#   iphone.sh estado    says how long the app has left
#
# The agent works from a copy of the sources in $CASA: launchd may not read ~/Documents.
set -uo pipefail
APP=net.cailmdaley.baraja
CASA="$HOME/Library/Application Support/Baraja"
AGENTE="$HOME/Library/LaunchAgents/$APP.renueva.plist"
PERFILES="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
DIA=86400

di() { echo "$(date '+%F %H:%M') $*"; }
falta() { echo "Baraja: $*" >&2; exit 1; }
avisa() { osascript -e 'on run {t}' -e 'display notification t with title "Baraja"' -e 'end run' "$1" >/dev/null; }

# When a provisioning profile runs out, in seconds since 1970.
caducidad() { date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$(security cms -D -i "$1" 2>/dev/null | plutil -extract ExpirationDate raw -)" +%s; }
# Seconds the copy on the phone has left.
queda() { echo $(( $(cat "$CASA/caduca" 2>/dev/null || echo 0) - $(date +%s) )); }

# Builds the sources in $1 for the phone $3, with $2 for the intermediate files. The app ends up in $PRODUCTO.
construye() {
	PRODUCTO="$2/Build/Products/Release-iphoneos/Baraja.app"
	# Xcode reuses a profile while it is valid. Without the old one it asks Apple for another, with seven new days.
	for p in "$PERFILES"/*.mobileprovision; do
		[ -f "$p" ] && security cms -D -i "$p" 2>/dev/null | grep -q "$APP" && [ $(( $(caducidad "$p") - $(date +%s) )) -lt $((6 * DIA)) ] && rm "$p"
	done
	# The first build names the phone, so that Apple's team learns of it. Later ones don't need it near, or ready.
	local destino="id=$3"; [ "$(cat "$CASA/telefono" 2>/dev/null)" = "$3" ] && destino="generic/platform=iOS"
	xcodebuild -project "$1/iPhone/Baraja.xcodeproj" -scheme BarajaMovil -destination "$destino" -derivedDataPath "$2" \
		-allowProvisioningUpdates -allowProvisioningDeviceRegistration build > "$CASA/xcodebuild.log" 2>&1 && return
	if grep -q 'No Accounts' "$CASA/xcodebuild.log"; then echo "Xcode has no Apple Account. Open Xcode > Settings > Apple Accounts and sign in."
	else grep -m1 'error: ' "$CASA/xcodebuild.log" | sed 's/.*error: //' ; echo "All of it is in $CASA/xcodebuild.log"; fi
	return 1
}

# Installs $PRODUCTO on the phone $1 and writes down when it stops opening.
pon() {
	xcrun devicectl --timeout 180 device install app --device "$1" "$PRODUCTO" > "$CASA/devicectl.log" 2>&1 || { grep -m1 -A2 'ERROR' "$CASA/devicectl.log"; return 1; }
	caducidad "$PRODUCTO/embedded.mobileprovision" > "$CASA/caduca"
	echo "$1" > "$CASA/telefono"
}

# The iPhone this Mac knows, one within reach before one that isn't: $ID, $PAR (whether it is paired) and $MODO (Developer Mode).
mira() {
	xcrun devicectl list devices --json-output "$CASA/lista.json" >/dev/null 2>&1
	read -r ID PAR MODO < <(jq -r '[.result.devices[] | select(.hardwareProperties.platform == "iOS" and (.hardwareProperties.reality // "physical") == "physical")]
		| sort_by(.connectionProperties.tunnelState == "unavailable") | .[0] // empty
		| [.hardwareProperties.udid // .identifier, .connectionProperties.pairingState // "unknown", .deviceProperties.developerModeStatus // "unknown"] | join(" ")' "$CASA/lista.json")
}

case "${1:-}" in
instala)
	mkdir -p "$CASA"; cd "$(dirname "$0")/.."
	mira
	[ -n "$ID" ] || falta "this Mac knows no iPhone. Connect it with a cable, unlock it, tap Trust, and run this again."
	if [ "$PAR" != paired ]; then
		echo "On the iPhone: unlock it, tap Trust and type its passcode. Waiting two minutes for that…"
		xcrun devicectl manage pair --device "$ID" > "$CASA/devicectl.log" 2>&1
		for _ in $(seq 24); do mira; [ "$PAR" = paired ] && break; sleep 5; done
		[ "$PAR" = paired ] || falta "the iPhone is still not paired. If it doesn't ask, unplug it, plug it in again, and run this again."
	fi
	[ "$MODO" != disabled ] || falta "Developer Mode is off. On the iPhone: Settings > Privacy & Security > Developer Mode, then Restart."
	echo "Building and signing…"
	construye . .build/iphone "$ID" || falta "not built."
	echo "Installing…"
	pon "$ID" || falta "not installed. Unlock the iPhone, keep it on the cable or on this Wi-Fi, and run this again."
	mkdir -p "$CASA/fuente"; rsync -a --delete Package.swift Sources Tests iPhone "$CASA/fuente/"; cp herramientas/iphone.sh "$CASA/"
	echo "Baraja is on the iPhone and opens until $(date -r "$(cat "$CASA/caduca")" '+%A %e %B, %H:%M')."
	;;
renueva)
	# Nothing to do while more than four of the seven days are left.
	[ -f "$CASA/telefono" ] && [ "$(queda)" -lt $((4 * DIA)) ] || exit 0
	ID=$(cat "$CASA/telefono"); motivo="Put the iPhone on this Mac's Wi-Fi or its cable."
	if xcrun devicectl --timeout 30 device info lockState --device "$ID" >/dev/null 2>&1; then
		m=$(construye "$CASA/fuente" "$CASA/construido" "$ID" && pon "$ID") && { di "renewed until $(date -r "$(cat "$CASA/caduca")")"; exit 0; }
		di "$m"; motivo="$m"
	fi
	# At most one notice a day.
	if [ "$(queda)" -lt $((2 * DIA)) ] && [ -z "$(find "$CASA/avisado" -mtime -1 2>/dev/null)" ]; then
		touch "$CASA/avisado"; h=$(( $(queda) / 3600 ))
		if [ $h -gt 0 ]; then avisa "It stops opening on the iPhone in $h hours. $motivo"; else avisa "It no longer opens on the iPhone. $motivo"; fi
	fi
	;;
agente)
	[ -f "$CASA/iphone.sh" ] || falta "install it once first, with make iphone."
	mkdir -p "$(dirname "$AGENTE")"
	cat > "$AGENTE" <<-FIN
	<?xml version="1.0" encoding="UTF-8"?>
	<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
	<plist version="1.0"><dict>
	<key>Label</key><string>$APP.renueva</string>
	<key>ProgramArguments</key><array><string>/bin/bash</string><string>$CASA/iphone.sh</string><string>renueva</string></array>
	<key>StartInterval</key><integer>7200</integer>
	<key>RunAtLoad</key><true/>
	<key>StandardOutPath</key><string>$CASA/renueva.log</string>
	<key>StandardErrorPath</key><string>$CASA/renueva.log</string>
	</dict></plist>
	FIN
	launchctl bootout "gui/$UID/$APP.renueva" 2>/dev/null
	launchctl bootstrap "gui/$UID" "$AGENTE" && echo "It will renew by itself. make olvida stops it."
	;;
olvida) launchctl bootout "gui/$UID/$APP.renueva" 2>/dev/null; rm -f "$AGENTE"; echo "No more renewals." ;;
estado) [ -f "$CASA/caduca" ] || falta "it has not been installed yet."; echo "Baraja opens until $(date -r "$(cat "$CASA/caduca")"), $(( $(queda) / 3600 )) hours from now." ;;
*) sed -n '2,9p' "$0"; exit 1 ;;
esac
