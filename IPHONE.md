# Baraja on the iPhone

No developer enrollment and no payment: a free Apple Account signs the app. The price is that a copy opens for seven days, and then has to be installed again. The Mac does that by itself whenever the two are near each other.

Every iPhone within reach gets it, and each keeps its own cards and its own memory. A second person needs nothing but their phone: no Apple Account of theirs is involved. The iPhone must have iOS 18 or later.

## Once, with the phone in your hand

1. On the Mac, open Xcode > Settings > Apple Accounts, press +, and sign in with your Apple Account.
2. Connect the iPhone to the Mac with a cable and unlock it. Tap **Trust** and type its passcode.
3. In this folder, run `make iphone`. It pairs the phone, and if something is missing it says what.
4. If it asks for Developer Mode, it waits while you do this: on the iPhone, Settings > Privacy & Security > **Developer Mode** (near the bottom; it appears once pairing has begun). Turn it on and tap **Restart**. After the restart unlock it, tap **Enable** and type the passcode. The installation goes on by itself.
5. If the Mac asks for your login password so that `codesign` can use a key, type it and choose **Always Allow**. The renewals need that.
6. Open Baraja on the iPhone. The first time it says the developer isn't trusted. Go to Settings > General > **VPN & Device Management**, tap your Apple Account, and trust it; if it offers **Allow & Restart**, accept. The phone needs internet for this step only.
7. Run `make renueva` on the Mac. From then on it renews by itself.

For the game's own voices, run `make voz` before `make iphone` (VOZ.md). Without them the iPhone's voice speaks, and it can be a better one: on the iPhone, Settings > Accessibility > Read & Speak > Voices > Spanish (Spain), and download one marked Premium or Enhanced. Baraja uses the best one it finds.

## What happens by itself

Every two hours the Mac looks at the date. While more than four of the seven days are left it does nothing. After that it looks for the iPhone, and if it is there it signs the last version you installed and puts it on again, without touching what the app has saved. If the phone isn't there it says nothing until fewer than two days are left; then it shows a notification, once a day at most.

It needs the Mac awake and online, and the iPhone unlocked at least once since it was turned on, either **on the Mac's cable** or **on the same Wi-Fi**. The cable always works, so when you charge the phone from the Mac, that is enough. Hotel and airport networks often keep devices from seeing each other. Apple documents the Wi-Fi way only for a shared network, so don't count on the phone's own hotspot.

`bash herramientas/iphone.sh estado` says how long is left. `make olvida` stops the renewals. After an iOS update, the phone may have to be paired again: connect the cable and run `make iphone`.

## If it stops opening while you are away

Don't delete it: deleting the app deletes what it has saved. Connect it to the Mac and run `make iphone`, and it is back for seven days. Without the Mac there is no way to renew it. Once installed, it needs no network to play.

Before a trip without the Mac, run `make iphone`: it leaves you between six and seven days.

## Renewing without the Mac

SideStore can renew an app from the phone itself, but it needs its own setup on a computer, a VPN profile, and your Apple password. In late December 2026 its tracker is full of failed sign-ins on iOS 27, so it isn't worth it for you today; look again if the week without the Mac becomes the usual case.

## Where this comes from

Checked on 29 December 2026: Apple's [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device), [Device Hub](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub), [running on a device](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices) and [trusting a developer](https://support.apple.com/en-us/118254); [SideStore's requirements](https://docs.sidestore.io/docs/installation/prerequisites) and [its open issues](https://github.com/SideStore/SideStore/issues).

## Matches in progress

An update keeps a half-played match unless the rules or what a card does have changed (`Encuentro.version`); then it can't be replayed and is dropped. Before installing such a version, look for one on each phone, and wait or ask if there is:

    xcrun devicectl device info files --device UDID --domain-type appDataContainer --domain-identifier net.cailmdaley.baraja --subdirectory "Library/Application Support/Baraja"

`partida.json` is there only while a match is unfinished. `devicectl device copy from` and `copy to` with the same options bring it here and put it back.
