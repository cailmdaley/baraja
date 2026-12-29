#!/bin/bash
# Puts Baraja on every iPhone within reach and keeps it alive there. IPHONE.md says what each order is for.
#
#   iphone.sh instala   builds this checkout, signs it and installs it on each phone
#   iphone.sh renueva   installs the last version again with a fresh signature, on each phone whose time it is, if it is near
#   iphone.sh agente    sets launchd to try `renueva` every two hours
#   iphone.sh olvida    removes that
#   iphone.sh estado    says how long each phone has left
#
# $CASA/telefonos has a file for each phone, named after its udid: when its copy stops opening, and the phone's name.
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
# For the phone $1: when its copy stops opening, the seconds it has left, and its name.
caduca() { head -1 "$CASA/telefonos/$1" 2>/dev/null || echo 0; }
queda() { echo $(( $(caduca "$1") - $(date +%s) )); }
nombre() { sed -n 2p "$CASA/telefonos/$1"; }

# Builds the sources in $1 for the phone $3, with $2 for the intermediate files. The app ends up in $PRODUCTO.
construye() {
	PRODUCTO="$2/Build/Products/Release-iphoneos/Baraja.app"
	# Xcode reuses a profile while it is valid. Without the old one it asks Apple for another, with seven new days.
	for p in "$PERFILES"/*.mobileprovision; do
		[ -f "$p" ] && security cms -D -i "$p" 2>/dev/null | grep -q "$APP" && [ $(( $(caducidad "$p") - $(date +%s) )) -lt $((6 * DIA)) ] && rm "$p"
	done
	# The first build names the phone, so that Apple's team learns of it. Later ones don't need it near, or ready.
	local destino="id=$3"; [ -f "$CASA/telefonos/$3" ] && destino="generic/platform=iOS"
	xcodebuild -project "$1/iPhone/Baraja.xcodeproj" -scheme BarajaMovil -destination "$destino" -derivedDataPath "$2" \
		-allowProvisioningUpdates -allowProvisioningDeviceRegistration build > "$CASA/xcodebuild.log" 2>&1 && return
	if grep -q 'No Accounts' "$CASA/xcodebuild.log"; then echo "Xcode has no Apple Account. Open Xcode > Settings > Apple Accounts and sign in."
	else grep -m1 'error: ' "$CASA/xcodebuild.log" | sed 's/.*error: //' ; echo "All of it is in $CASA/xcodebuild.log"; fi
	return 1
}

# Installs $PRODUCTO on the phone $1, called $2, and writes down when it stops opening.
pon() {
	xcrun devicectl --timeout 180 device install app --device "$1" "$PRODUCTO" > "$CASA/devicectl.log" 2>&1 || { grep -m1 -A2 'ERROR' "$CASA/devicectl.log"; return 1; }
	mkdir -p "$CASA/telefonos"; { caducidad "$PRODUCTO/embedded.mobileprovision"; echo "$2"; } > "$CASA/telefonos/$1"
}

# The iPhones within reach, or not paired yet, a line each: udid, whether it is paired, Developer Mode, name. With $1, only that one.
mira() {
	xcrun devicectl list devices --json-output "$CASA/lista.json" >/dev/null 2>&1
	jq -r --arg id "${1:-}" '.result.devices[] | select(.hardwareProperties.platform == "iOS" and (.hardwareProperties.reality // "physical") == "physical")
		| select(.connectionProperties.tunnelState != "unavailable" or .connectionProperties.pairingState != "paired")
		| [.hardwareProperties.udid // .identifier, .connectionProperties.pairingState // "unknown", .deviceProperties.developerModeStatus // "unknown", .deviceProperties.name // "iPhone"]
		| select($id == "" or .[0] == $id) | join(" ")' "$CASA/lista.json"
}
# Waits until the phone $1 is as the pattern $2 says, for $3 tries of five seconds.
espera() { for _ in $(seq "$3"); do [[ "$(mira "$1")" == $2 ]] && return; sleep 5; done; return 1; }

# Everything one phone needs: $1 udid, $2 paired or not, $3 Developer Mode, $4 its name.
instala() {
	if [ "$2" != paired ]; then
		echo "$4: unlock it, tap Trust and type its passcode. Waiting for that…"
		xcrun devicectl manage pair --device "$1" > "$CASA/devicectl.log" 2>&1
		espera "$1" "* paired *" 24 || { echo "$4 is still not paired. If it doesn't ask, unplug it, plug it in again, and run this again."; return 1; }
	fi
	if [[ "$(mira "$1")" == "* disabled *" || "$3" == disabled ]]; then
		echo "$4: turn on Settings > Privacy & Security > Developer Mode (near the bottom), tap Restart, and afterwards unlock it, tap Enable and type the passcode. Waiting up to ten minutes for that…"
		espera "$1" "* paired enabled *" 120 || { echo "$4 still has Developer Mode off. Run this again when it is on."; return 1; }
	fi
	echo "$4: building and signing…"; construye . .build/iphone "$1" || return 1
	echo "$4: installing…"; pon "$1" "$4" || { echo "Not installed. Unlock $4, keep it on the cable or on this Wi-Fi, and run this again."; return 1; }
	echo "Baraja is on $4 and opens until $(date -r "$(caduca "$1")" '+%A %e %B, %H:%M')."
}

case "${1:-}" in
instala)
	mkdir -p "$CASA"; cd "$(dirname "$0")/.."
	lista=$(mira "${2:-}"); [ -n "$lista" ] || falta "no iPhone within reach. Connect it with a cable, unlock it, tap Trust, and run this again."
	bien=0
	while read -r id par modo quien <&3; do instala "$id" "$par" "$modo" "$quien" || bien=1; done 3<<< "$lista"
	mkdir -p "$CASA/fuente"; rsync -a --delete Package.swift Sources Tests iPhone "$CASA/fuente/"; cp herramientas/iphone.sh "$CASA/"
	exit $bien
	;;
renueva)
	for f in "$CASA/telefonos"/*; do
		id=$(basename "$f")
		# Nothing to do while more than four of the seven days are left.
		[ -f "$f" ] && [ "$(queda "$id")" -lt $((4 * DIA)) ] || continue
		quien=$(nombre "$id"); motivo="Put it on this Mac's Wi-Fi or its cable."
		if xcrun devicectl --timeout 30 device info lockState --device "$id" >/dev/null 2>&1; then
			m=$(construye "$CASA/fuente" "$CASA/construido" "$id" && pon "$id" "$quien") && { di "$quien renewed until $(date -r "$(caduca "$id")")"; continue; }
			di "$quien: $m"; motivo="$m"
		fi
		# At most one notice a day for each phone.
		if [ "$(queda "$id")" -lt $((2 * DIA)) ] && [ -z "$(find "$CASA/avisado-$id" -mtime -1 2>/dev/null)" ]; then
			touch "$CASA/avisado-$id"; h=$(( $(queda "$id") / 3600 ))
			if [ $h -gt 0 ]; then avisa "It stops opening on $quien in $h hours. $motivo"; else avisa "It no longer opens on $quien. $motivo"; fi
		fi
	done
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
estado)
	for f in "$CASA/telefonos"/*; do [ -f "$f" ] && id=$(basename "$f") && echo "$(nombre "$id"): until $(date -r "$(caduca "$id")"), $(( $(queda "$id") / 3600 )) hours from now."; done ;;
*) sed -n '2,10p' "$0"; exit 1 ;;
esac
