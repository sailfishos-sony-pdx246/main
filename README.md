<!--
SPDX-FileCopyrightText: Johannes Meyer zum Alten Borgloh
SPDX-License-Identifier: CC-BY-SA-4.0
-->

# Sailfish OS for the Sony Xperia 10 VI (pdx246)

A community port of Sailfish OS 5.2.0.23 to the Sony Xperia 10 VI (XQ-ES54, XQ-ES72), built
with libhybris on top of the LineageOS 23.2 (Android 16) port for the same phone.

**Status:** thirteenth release (2026-12-31): Sailfish OS 5.2.0.23 on any LineageOS 23.2 build for
pdx246 (tested with the builds of 2026-11-28, 2026-11-02 and 2026-09-24). Download the image from
the [releases](https://github.com/sailfishos-sony-pdx246/main/releases/latest) and flash it as
[INSTALL.md](INSTALL.md) describes, or from Chrome, Edge or Brave with the
[web installer](https://sailfishos-sony-pdx246.github.io/web-installer/), or build it yourself
([BUILD.md](BUILD.md)). Android apps run with Waydroid, which is part of the image, each in a
window of its own: the Waydroid app sets Android up at its first start, without or with Google
apps, and Settings can remove it again ([INSTALL.md](INSTALL.md), section 8).

## What works

Tested on the developer's phone (XQ-ES54):

- Calls over VoLTE (ringback tone, DTMF, mic mute, hold, swap, merging into a conference), SMS
  (with delivery reports), USSD, mobile data on LTE
- A SIM card (with its PIN) and the phone's eSIM, one of them or both at the same time on LTE; an
  eSIM has to be set up before the installation ([INSTALL.md](INSTALL.md), section 1)
- Wi-Fi, Wi-Fi hotspot (2.4 GHz), Bluetooth (audio and headset calls)
- Audio: speaker, earpiece, wired headphones
- Cameras: back (including the ultrawide) and front, photos and videos with sound; video
  playback in Gallery and the browser
- GNSS (not yet in the browser, see below), NFC (tag and card detection), fingerprint unlock
- Encrypted user data: the first start encrypts it, and every start asks for the security code
  ([INSTALL.md](INSTALL.md), section 3)
- USB: MTP, developer mode, charging only, charging with the charging limit from Settings
- Standby (10-12.5 mA overnight, depending on how long Sailfish OS keeps scanning for Wi-Fi
  networks; 14.9 mA with Android in the background and an account syncing every 30 minutes)
- Android apps with Waydroid: graphics with the GPU, touch, network, audio and video; every
  Android app in a window of its own, with its own cover in the app switcher (a setting brings
  back one window for all of Android); Android keeps running in the background, the Android
  apps you install start from the app grid, and their notifications appear in Sailfish OS;
  Android's storage is the folder `android_storage` in Sailfish OS; optionally with Google Play;
  Android's updates and uninstalling Android apps from Settings
- The Jolla Store with a Jolla account: Jolla's own apps, such as Notes, Calendar, Email,
  Documents, Media and Weather (Android App Support is not available for this port)
- Updates of the port's packages and upgrades to new Sailfish OS releases from the port's own
  package repository, without flashing ([INSTALL.md](INSTALL.md), section 7)

## Known issues

- Location does not work in the browser: Sailfish OS 5.2's browser does not take the positions
  from the location service, although the GPS has a fix within seconds outdoors. The problem is in
  the browser, not in the port: Jolla's own phone
  [has it too](https://forum.sailfishos.org/t/jp2601-location-not-working-in-openstreetmap-org-in-the-native-browser/33106).
- Rarely, the phone's audio service fails during the start; the keypad for the security code then
  appears after about 40 seconds instead of about 13.
- Waydroid: notifications of Android apps' running services stay in Android (a ringing alarm or
  timer, a music app's controls), and notifications that show only an app's own layout (a running
  timer's countdown) do not appear. With a window for each app, Android's own apps (its Clock,
  Contacts) are not in the app grid, apart from its browser, and a home app other than Android's
  own, such as KISS, shows up as an extra, empty window. An installation question left
  unanswered closes when you go to the home screen (Android ends it as well): start the
  installation again, for example from the download's notification. The app grid's cross does
  not uninstall Android apps; Settings does. Without Google apps, apps that depend on Google's
  services may not work; with them, Google sees Waydroid as an uncertified device (registered
  once in Settings).
- The call screen does not group merged calls into a conference (no participant list); "End
  call" ends the whole conference. This comes from Sailfish OS's call handling, not from the
  port.
- Without an eSIM, the settings show SIM card 2 as "unknown": it is the phone's empty eSIM.
- The hotspot runs on 2.4 GHz only.
- Upgrading to a new Sailfish OS release works only once the port supports that release: an
  upgrade (`version --dup`, `sfos-upgrade`) to a release that the port's package repository does
  not have yet removes the port's packages ([INSTALL.md](INSTALL.md), section 7).
- Not tested yet: reading NFC NDEF tags, NFC card emulation.

## Repositories

All in [github.com/sailfishos-sony-pdx246](https://github.com/sailfishos-sony-pdx246):

| Repository | What |
|---|---|
| `main` (this one) | build instructions, local manifests, platform patches, build scripts |
| `web-installer` | the [web installer](https://sailfishos-sony-pdx246.github.io/web-installer/): flashing from the browser over WebUSB |
| `droid-hal-pdx246` | droid-hal packaging (`rpm/` in the tree) |
| `droid-config-pdx246` | configuration, patterns and kickstart |
| `droid-hal-version-pdx246` | image version package |
| `droid-hal-img-boot-pdx246` | boot and recovery image package |
| `android_device_sony_pdx246`, `android_kernel_sony_sm6450` | the LineageOS port's device tree and kernel with the Sailfish OS changes (branch `hybris-23.2`) |
| `libhybris`, `libhybris-source`, `ofono-binder-plugin`, `ofono-binder-plugin-ext-qti`, `geoclue-providers-hybris`, `libncicore`, `nfcd-binder-plugin`, `droid-bthelper`, `waydroid`, `waydroid-runner`, `gbinder-python`, `pulseaudio-modules-droid` | middleware with this port's fixes (branches `pdx246-*`) |
| `dnsmasq-pdx246` | dnsmasq for Waydroid's container network (Jolla's repositories do not have it) |
| `waydroid-ota` | Waydroid's download channel: the Android images the port is tested with |
| `waydroid-overlay-pdx246`, `android_hardware_waydroid` | the Android parts for a window per Android app, built for the images of `waydroid-ota`, and the source of their display driver and task HAL (branch `pdx246-alien`) |

The port's packages for phones are in its package repository,
https://sailfish.jzab.de/repo/pdx246/, one directory per Sailfish OS release.

## Licences

Each repository keeps the licence of the official code it builds on: the device-side packaging
follows mer-hybris' templates (BSD-3-Clause for droid-hal and droid-hal-version, GPL-2.0-only for
droid-config and the boot images), forks keep their upstream licence, the scripts here are
BSD-3-Clause and the documentation is CC-BY-SA-4.0. Patches keep the licence of the project they
change. Jolla's closed Sailfish OS components are not part of these repositories; images built
from them install those from Jolla's repositories.

## Credits

Sailfish OS and its porting kit are Jolla's and mer-hybris'. This port builds on the work of the
Sailfish OS community ports for Sony phones: the Xperia 1/5 IV port (sailfishos-sony-nagara, with
rinigus' AIDL IMS plugin and droid-bthelper) and the Xperia 10 IV/10 V port (sharks-dev), on
Halium (droidmedia's Android 16 adaptation, the audio compatibility layer) and on the LineageOS
23.2 port for the Xperia 10 VI. Android apps run with Waydroid, with sailfishos-open's packaging
and runner; the window for each Android app comes from the Sailfish OS port for the Nothing
Phone (3a) (sfosasteroids).
