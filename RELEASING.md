<!--
SPDX-FileCopyrightText: Johannes Meyer zum Alten Borgloh
SPDX-License-Identifier: CC-BY-SA-4.0
-->

# Making a release

How a release of the Sailfish OS port for the Sony Xperia 10 VI is prepared, built, tested and
published, and how a package update reaches phones between releases (the last section). The
build itself is described in [BUILD.md](BUILD.md), the installation in [INSTALL.md](INSTALL.md).

## Names

- **Tag:** `v<Sailfish OS release>-<YYYYMMDD>` on this repository's release commit, a lightweight
  tag, for example `v5.2.0.22-20261101`. A second release on the same day ends in `-2`.
- **Title:** `Sailfish OS <release> for the Xperia 10 VI (<YYYY-MM-DD>)`.
- **Image:** `Sailfish_OS-<release>-pdx246-0.0.1.<YYYYMMDDHHMM>.zip`. The number is the build stamp
  of droid-hal-version-pdx246 (BUILD.md step `v`), so every build has its own.

## 1. Prepare

1. Commit and push every repository that changed; pushes are fast-forwards. For a fork with a new
   branch, make that branch the default branch, and push the upstream tag that the package version
   is derived from (a fork created with only the default branch has no tags).
2. Pin `local_manifests/*.xml` and the commits in `scripts/build-packages-sdk.sh` to what was
   pushed, and check that every pin of a `sailfishos-sony-pdx246` project equals the head of its
   `upstream` branch:
   `git ls-remote https://github.com/sailfishos-sony-pdx246/<name> refs/heads/<branch>`.
3. Update `README.md` (status, what works, known issues), `INSTALL.md` (image name, the tested
   LineageOS builds) and `BUILD.md` (release numbers, branches and commits, steps).
4. Sailfish OS runs on any LineageOS 23.2 build for pdx246 (Android 16); INSTALL.md section 1
   names the builds it was tested with. When a newer 23.2 build is out, test the release on it
   (section 3) and add it to INSTALL.md and to the web installer (section 4, step 9). The device
   repositories in `local_manifests/pdx246.xml` are the sources of the port's own kernel and
   device tree. Sailfish OS boots its own kernel, so the kernel fixes of a LineageOS build reach
   it only through the kernel's `hybris-23.2` branch: merge the kernel commit of the newest 23.2
   build into it (its 5.10 LTS updates and the fixes of Android's security bulletins), build the
   Android half and steps `d` and `imgboot` (section 2), and test that kernel with the release.
5. If the release is tested with other Android images for Waydroid: put their entries from
   Waydroid's channel (ota.waydro.id) into `waydroid-ota` (`system/lineage/waydroid_arm64/VANILLA.json`,
   `vendor/waydroid_arm64/HALIUM_16.json`) and their dates into INSTALL.md section 8. Phones set
   Android up from that channel, and Settings, Apps, Waydroid offers its newer entries to phones
   that have Android already (waydroid-runner 0.12.0 and later), so its files change only
   together with a tested release. The Android parts for a window per Android app
   (`waydroid-overlay-pdx246`) are built for the channel's images: build them for the new images
   (its README) and test the windows with them in the same release, as Android set up from other
   images runs in one window.

## 2. Build

Build from the pinned commits as BUILD.md describes: the Android half when the kernel, the device
tree or an Android patch changed (then also steps `d` and `imgboot`), the packages (Waydroid and
its dependencies among them: they are in the image) and the image (step `i`).

Compare the image's `.packages` list with the previous release's: every added, removed or changed
package should follow from the release's changes or from Jolla's repositories. Test packages and
debugging aids installed on a test phone by hand never belong in the image.

## 3. Test

First update a phone that runs the previous release through the package repository. Put the
packages the release changed into the testing repository,
`https://sailfish.jzab.de/repo/pdx246-testing/<Sailfish OS release>/aarch64/` (as in section 4,
step 2), and add it on the phone as root:
`ssu ar pdx246-testing 'https://sailfish.jzab.de/repo/pdx246-testing/%(release)/%(arch)/'`.
`zypper ref` and `zypper up` should then install exactly those packages, and
`zypper dup --dry-run` should have nothing to do. Remove the testing repository again with
`ssu rr pdx246-testing`.

For a new Sailfish OS release, give the testing repository a directory for it with the port's
whole package set, and upgrade the phone to it. After `ssu re <release>` and `zypper ref`,
`zypper dup --dry-run` should plan upgrades only, with no package removed or downgraded; then run
`version --dup` and restart, as INSTALL.md section 7 describes. Publish the directory (section 4,
step 2) as soon as this test has passed, before the image: until it exists, a phone that upgrades
to the new release loses the port's packages.

Then flash the image with `flash.sh` onto a phone running the newest LineageOS 23.2 build, as
INSTALL.md describes (a fresh install, not a phone updated package by package), and check:

- the first start: language, encryption, security code, setup, and the lock screen after the
  tutorial, with a SIM card that asks for its PIN;
- the start without an active eSIM, the usual case for users: the eSIM chip is then a card
  without applications. On a phone with an eSIM profile, simulate it;
- calls, SMS, Wi-Fi and the camera: the parts a kernel update breaks first;
- Waydroid: Android set up from the Waydroid app (INSTALL.md section 8), an Android app with
  network, and after a reboot no Waydroid until the app is opened;
- the package repository: `ssu lr` lists `adaptation-community`, `zypper ref` works and
  `zypper up` has nothing to do;
- what the release changed.

Check the whole list below only when the release changes the drivers' side of the port: the
kernel's configuration, the device tree, the adaptation packages (droid-hal, droid-config) or
the vendor firmware of the LineageOS base. The release notes name the LineageOS build the
release was tested on, not each part that was tested.

- calls over VoLTE (ringback tone, DTMF, hold, conference), SMS both ways, mobile data;
- Wi-Fi, the hotspot, Bluetooth audio and headset calls;
- speaker, earpiece, wired headphones, and the sound and vibration of a real SMS;
- the cameras (photos, videos with sound), video playback in Gallery and the browser;
- GNSS outdoors, NFC, fingerprint unlock, the sensors (rotation, proximity, light);
- USB modes (MTP, developer mode, charging only), charging and the charging limit;
- standby overnight (current and time suspended).

If `flash-config.sh` changed, also run the new zip through the
[web installer](https://github.com/sailfishos-sony-pdx246/web-installer) against its simulated
phone (`?mock=1`, see its README): it refuses operations it does not know.

Fix what fails, or list it in the known issues.

## 4. Publish

1. Collect the assets: the image zip, its `.packages` list and a `SHA256SUMS` of both.
2. Put the release's packages into the package repository,
   `https://sailfish.jzab.de/repo/pdx246/<Sailfish OS release>/aarch64/`: the packages of the
   image's `.packages` list that came from `droid-local-repo` and are not there yet, the same
   files that were tested. Copy them with rsync over SSH, check their SHA-256 on the server and
   update the metadata with `createrepo_c --update --general-compress-type=gz .`. A published
   file is never replaced (a rebuilt package gets a new version or release number), older
   versions stay, and a new Sailfish OS release gets its directory only with the port's whole
   package set: an upgrade can replace or remove the packages missing from it.
3. Write the release notes: what's new, upgrading from the previous release, before you install,
   the files with their checksums, what works, known issues, sources and credits.
4. Check the pushed commits, the release notes and the text assets for private data: IP and MAC
   addresses, serial numbers, IMEIs, phone numbers, network names, local paths.
5. Tag the release commit and push the tag:
   `git tag v<release>-<date>` and `git push origin v<release>-<date>`.
6. Create the release as a draft:
   `gh release create v<release>-<date> --repo sailfishos-sony-pdx246/main --draft --verify-tag --title "<title>" --notes-file release-notes.md <assets>`.
7. Compare the digests GitHub computed with `SHA256SUMS`, using the draft's id from
   `gh api repos/sailfishos-sony-pdx246/main/releases --jq '.[] | select(.draft) | .id'`:
   `gh api repos/sailfishos-sony-pdx246/main/releases/<id> --jq '.assets[] | "\(.digest) \(.name)"'`.
8. Publish the draft as the latest release:
   `gh api -X PATCH repos/sailfishos-sony-pdx246/main/releases/<id> -F draft=false -f make_latest=true`.
9. Add the release to the web installer: its tag, image file name, size and SHA-256 in `releases`
   in `js/device-pdx246.js` of `web-installer`, and push; GitHub Pages publishes it within a
   minute. Until then the page warns that the image is unknown. A newly tested LineageOS build
   goes first in `lineage.releases`: its tag and link, its OTA zip's name, size and SHA-256 (the
   page names the newest one for the option "Install Sailfish OS from Sony's Android") and the
   sums of its images. Other 23.2 builds are accepted with a note.

## Package updates between releases

A fixed or improved package can reach phones before the next release: the package repository
serves it to `zypper up` (INSTALL.md section 7). Such an update has no image, no tag and no GitHub
release.

1. Raise the package's version or release number (a published file is never replaced), commit
   and push its repository, build the package (BUILD.md) and test it on a phone, installed with
   `rpm -Uvh`.
2. Put the tested file into the testing repository, as in section 4, step 2.
3. On a phone with the published version (go back to it with `rpm -Uvh --oldpackage` if needed),
   add the testing repository as in section 3 and run `zypper ref`. `zypper lu` should list
   exactly the new package, and `zypper up` should install the tested file: compare
   `rpm -q --qf '%{SIGMD5}\n' <name>` on the phone with `rpm -qp --qf '%{SIGMD5}\n' <file>`.
   `zypper dup --dry-run` should have nothing to do. Remove the testing repository again with
   `ssu rr pdx246-testing`.
4. Put the same file into the package repository (section 4, step 2); phones get it with their
   next `zypper up`.
5. Pin the pushed commit in `local_manifests/*.xml`, update BUILD.md, and INSTALL.md and README.md
   where users see the change, and push this repository: the next release's image then builds
   the same package.
