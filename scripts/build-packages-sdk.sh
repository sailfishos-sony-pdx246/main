#!/bin/bash
# SPDX-FileCopyrightText: Johannes Meyer zum Alten Borgloh
# SPDX-License-Identifier: BSD-3-Clause
#
# Sailfish OS: build the pdx246 packages and the image in the Platform SDK.
# Run from the host (asks for the sudo password once, through sdk-chroot):
#   $PLATFORM_SDK_ROOT/sdks/sfossdk/sdk-chroot bash /parentroot<this repo>/scripts/build-packages-sdk.sh [step...]
# The tree is ANDROID_ROOT from ~/.hadk.env; logs go to $PDX246_LOG_DIR, by default to
# build-logs/ next to the tree.
# Steps, in order (default: all): d c pa mw dynparts geoclue ofonobinder imsqti nfc bthelper
#   dnsmasq gbinder-python waydroid-sensors waydroid runner waydroid-overlay g imgboot v i
# Extra steps (not in the default list): libhybris, padroid
# Each step logs to pkg-<date>-<step>.log and the run stops at the first failure,
# so it can be resumed by naming the remaining steps.
# After d, always rebuild imgboot too: droid-hal-pdx246-img-boot requires the exact
# version-release of droid-hal-pdx246-kernel-dtbo, so an old img-boot makes mic's resolver
# fail in step i ("nothing provides droid-hal-pdx246-kernel-dtbo = ...", 2026-10-06).
set -uo pipefail
source "$HOME/.hadk.env"
# The Sailfish OS release this checkout is made for (its pins and steps). The image takes Jolla's
# packages from RELEASE's repositories, so ~/.hadk.env must name this one. Keep it equal to
# RELEASE in install-sdks.sh.
PORT_RELEASE=5.2.0.23
[ "${RELEASE:-}" = "$PORT_RELEASE" ] || {
	echo "~/.hadk.env has RELEASE=\"${RELEASE:-}\", but this checkout builds $PORT_RELEASE: fix ~/.hadk.env (BUILD.md section 2)"
	exit 1
}
LOGDIR=${PDX246_LOG_DIR:-$(dirname "$ANDROID_ROOT")/build-logs}
BP=rpm/dhd/helpers/build_packages.sh
cd "$ANDROID_ROOT" || { echo "no ANDROID_ROOT $ANDROID_ROOT"; exit 1; }
mkdir -p "$LOGDIR" || { echo "cannot create $LOGDIR"; exit 1; }
[ "$#" -gt 0 ] || set -- d c pa mw dynparts geoclue ofonobinder imsqti nfc bthelper dnsmasq \
	gbinder-python waydroid-sensors waydroid runner waydroid-overlay g imgboot v i

run() {
	local step=$1; shift
	local log=$LOGDIR/pkg-$(date +%F)-$step.log
	echo "=== $(date +%T) step $step: $*" | tee -a "$LOGDIR/pkg-$(date +%F)-summary.log"
	"$@" 2>&1 | tee "$log"
	local rc=${PIPESTATUS[0]}
	echo "=== $(date +%T) step $step: rc=$rc" | tee -a "$LOGDIR/pkg-$(date +%F)-summary.log"
	# mic can fail (e.g. a resolver problem) while build_packages.sh -i still exits 0.
	if [ "$rc" -eq 0 ] && [ "$step" = i ] && grep -qE "^Error|resolver problem" "$log"; then
		rc=1; echo "=== $(date +%T) step $step: mic reported an error, treating as rc=1" | tee -a "$LOGDIR/pkg-$(date +%F)-summary.log"
	fi
	[ "$rc" -eq 0 ] || { echo "Stopped at step $step; see $log"; exit "$rc"; }
}

# A fresh target cannot install droid-hal-version's build dependencies: mb2 asks zypper for them
# by capability, our droid-config obsoletes Jolla's usb-moded-defaults, and zypper's
# non-interactive mode cancels that vendor change ("Solution 1: install droid-config-pdx246 from
# vendor sony"), so nothing of the transaction is installed (clean build, 2026-10-12). Installing
# droid-config-$DEVICE by name first accepts it, as step c does for the bluez5 config; a target
# that has droid-config from earlier builds never meets the question.
config_in() {
	sdk-assistant -y maintain "$VENDOR-$DEVICE-$PORT_ARCH" zypper -n \
		--plus-repo "$ANDROID_ROOT/droid-local-repo/$DEVICE" in "droid-config-$DEVICE"
}

# Packaging repos with the source as the submodule upstream/: mb2 builds in place inside
# upstream/ and skips %prep, so with "patch" the spec's patches are applied here, in spec
# order. Patches inside %if blocks are skipped: their conditions are about other Sailfish OS
# releases (gbinder-python's patch for Cython before 3), and this script does not evaluate
# them. upstream/ is put back on the commit the packaging repo records before and after the
# build (the build leaves its output there).
# usage: upstream_mw step directory-in-hybris/mw spec [patch]
upstream_mw() {
	local step=$1 dir=hybris/mw/$2 spec=$3 patch=${4:-}
	run $step-clean sh -c "[ -e $dir/upstream/.git ] || { echo '$dir/upstream is not checked out: git -C $dir submodule update --init'; exit 1; }; git -C $dir submodule update -q --force upstream && git -C $dir/upstream clean -fdxq"
	[ -z "$patch" ] || run $step-patch sh -c "cd $dir && for p in \$(sed -n '/^%if/,/^%endif/d; s/^Patch[0-9]*:[[:space:]]*//p' $spec); do echo \"applying \$p\"; git -C upstream apply \"../rpm/\$p\" || exit 1; done"
	run $step $BP -o -N --mw=$2 --spec=$spec
	run $step-reset sh -c "git -C $dir submodule update -q --force upstream && git -C $dir/upstream clean -fdxq"
}

case " $* " in *" d "*) case " $* " in *" imgboot "*) ;; *) echo "Note: step d without imgboot; the image step will fail on the img-boot version pin." ;; esac ;; esac

# The build target takes the port's packages from droid-local-repo only. droid-config carries
# the port's package repository since release 9 (an ssu feature file for adaptation-community);
# installed in the target, it points that repository at the server with the target's own
# release (5.1.0.11 here), which the server does not have. zypper's refresh in the target then
# fails, its searches exit with 106, and build_packages.sh -c stops ("Could not determine if
# community-adaptation package is available", 2026-12-11). Off in the target; ssu dr does
# nothing when it is off already.
run target-repo sdk-assistant -y maintain "$VENDOR-$DEVICE-$PORT_ARCH" ssu dr adaptation-community

for step in "$@"; do
	case $step in
	d) run d $BP -d ;;                      # droid-hal-pdx246 (rpm/)
	# -o (offline) wherever middleware is built: sailfish.xml pins it, repo leaves those checkouts
	# on a detached HEAD, and build_packages.sh's `git pull` fails there (and would move them off
	# the pin). Step c builds community-adaptation first, so it needs -o too.
	c) run c $BP -o -c ;;                   # droid-config-pdx246 (hybris/droid-configs)
	# pulseaudio-modules-droid: the port's fork, branch pdx246-14.2.110 = 14.2.110 (7ca34de, the
	# version in Sailfish OS 5.2) plus the hw module reference fix for output streams that
	# fail to open (PulseAudio aborted at every stop), pinned as in sailfish.xml.
	pa)
		if [ ! -d hybris/mw/pulseaudio-modules-droid ]; then
			run pa git clone https://github.com/sailfishos-sony-pdx246/pulseaudio-modules-droid.git hybris/mw/pulseaudio-modules-droid
		fi
		run pa-checkout git -C hybris/mw/pulseaudio-modules-droid checkout bfe2cf3e671f393e612e9c322cc15a5057346cda ;;
	# pulseaudio-modules-droid alone (the mw step also builds it).
	padroid) run padroid $BP -o --mw=pulseaudio-modules-droid ;;
	# The default middleware set (what a bare `build_packages.sh --mw` builds for Android 11 and
	# later) without mce-plugin-libhybris (only mce's LED backends; the phone has no notification
	# LED), one package at a time: with a bare --mw, build_packages.sh asks before each package
	# ([Y/n/all]), and an unattended run stalls there (behind sudo's pty the read stops it).
	mw) for p in libhybris pulseaudio-modules-droid pulseaudio-modules-droid-hidl \
	        qt5-qpa-hwcomposer-plugin; do
	        run mw-$p $BP -o --mw=$p
	    done ;;
	dynparts) run dynparts $BP -o --mw=https://github.com/sailfish-on-nabu/parse-android-dynparts ;;
	# geoclue-providers-hybris: the port's branch in hybris/mw, pdx246-0.3.2 (0.3.2, the version
	# in Sailfish OS 5.2.0.23, plus the AIDL interface-version check); offline so build_packages
	# does not git pull it. It needs libgbinder 1.1.47, newer than the 5.1.0.11 target's: the
	# target gets the libgbinder of the release the image is built for.
	geoclue)
		run geoclue-libgbinder sdk-assistant -y maintain "$VENDOR-$DEVICE-$PORT_ARCH" zypper -n \
			--plus-repo "https://releases.jolla.com/releases/$PORT_RELEASE/jolla-hw/adaptation-common/$PORT_ARCH/" \
			in "libgbinder-devel>=1.1.47"
		run geoclue $BP -o --mw=geoclue-providers-hybris --spec=rpm/geoclue-providers-hybris-binder.spec ;;
	# ofono-binder-plugin: the port's branch in hybris/mw, pdx246-1.1.28 (1.1.28, the version in
	# Sailfish OS 5.2.0.23, plus the upstream change for cards without applications, in 1.1.42:
	# without an active eSIM the lock screen waited for the eSIM's state forever). Like geoclue,
	# it needs a newer library than the 5.1.0.11 target's: libgbinder-radio 1.6.2.
	ofonobinder)
		run ofonobinder-libgbinder-radio sdk-assistant -y maintain "$VENDOR-$DEVICE-$PORT_ARCH" zypper -n \
			--plus-repo "https://releases.jolla.com/releases/$PORT_RELEASE/jolla-hw/adaptation-common/$PORT_ARCH/" \
			in "libgbinder-devel>=1.1.47" "libgbinder-radio-devel>=1.6.2"
		run ofonobinder $BP -o --mw=ofono-binder-plugin --spec=rpm/ofono-binder-plugin.spec ;;
	# AIDL IMS client for oFono (VoLTE, SMS over IMS): rinigus/ofono-binder-plugin-ext-qti with the
	# port's fixes, branch pdx246-0.1.1-aidl (on tag 0.1.1+aidl, f5bbe27).
	imsqti) run imsqti $BP -o --mw=ofono-binder-plugin-ext-qti --spec=rpm/ofono-binder-plugin-ext-qti.spec ;;
	# NFC: mer-hybris/libncicore (branch pdx246-1.2.0: passive-only reader polling)
	# and nfcd-binder-plugin (branch pdx246-1.2.1: CORE_INIT_RSP for HIDL coreInitialized).
	# libncicore first, the plugin links against it. build_packages.sh builds with mb2
	# --no-check, so libncicore's unit tests run separately in the target (sb2, qemu).
	nfc) run nfc-libncicore $BP -o --mw=libncicore --spec=rpm/libncicore.spec
	     run nfc-libncicore-test sb2 -t "$VENDOR-$DEVICE-$PORT_ARCH" -m sdk-build make -C hybris/mw/libncicore test
	     run nfc-binder $BP -o --mw=nfcd-binder-plugin --spec=rpm/nfcd-binder-plugin.spec ;;
	# Bluetooth headset call audio: droid-bthelper tells the audio HAL (setConnectedState) when an
	# HFP/HSP headset connects; without it PAL rejects BT_SCO=on. The Nagara port's helper with the
	# port's fixes, branch pdx246-0.3.0 on upstream 511bcd9 (audio@7.0, as pdx246 serves).
	bthelper) run bthelper $BP -o --mw=droid-bthelper --spec=rpm/droid-bthelper.spec ;;
	# libhybris alone (the mw step also builds it): branch pdx246-0.0.5.58 = 0.0.5.58 plus 'keep
	# libcutils loaded at exit' (getprop/setprop aborted in the atexit dlclose). Not in the default list.
	libhybris) run libhybris $BP -o --mw=libhybris --spec=rpm/libhybris.spec ;;
	# Waydroid's dependencies that Jolla's repositories do not have. dnsmasq: the port's
	# packaging of dnsmasq 2.93, the program only (Waydroid runs it on its container network).
	# Not in hybris/mw/dnsmasq: build_packages.sh would build AOSP's external/dnsmasq instead.
	dnsmasq) upstream_mw dnsmasq dnsmasq-pdx246 rpm/dnsmasq.spec ;;
	# python3-gbinder: sailfishos-chum/gbinder-python with the port's fixes, branch
	# pdx246-1.3.1: the spec parses in the Platform SDK, and Reader.read_byte_array (Android
	# notifications with a picture crashed Waydroid's session). Chum's patch for Cython before 3
	# is inside %if and not applied.
	gbinder-python) upstream_mw gbinder-python gbinder-python rpm/gbinder-python.spec patch ;;
	# waydroid-sensors: sailfishos-open/waydroid-sensors unchanged; its patch (cstdint) is
	# needed with GCC 13.
	waydroid-sensors) upstream_mw waydroid-sensors waydroid-sensors rpm/waydroid-sensors.spec patch ;;
	# Waydroid (in the image through the configuration pattern, dormant until the Waydroid app
	# sets Android up): sailfishos-open/waydroid at hybris/mw/waydroid, branch pdx246-1.6.3
	# (upstream 1.6.3 as submodule, patches in rpm/). mb2 builds in place inside upstream/ and
	# skips %prep, so the patches would silently be left out (the first build packaged plain
	# 1.6.3, 2026-10-23); %prep must not run in place either, %setup would remove upstream/. So
	# the spec's patches are applied here, in spec order, on the clean tag, and the submodule
	# is put back on the clean tag afterwards.
	# -N: the version comes from the spec, not from the packaging repo's tags.
	# Without a checked-out submodule, git -C upstream would act on the packaging repo itself.
	# clean -x: ignored files too (Python caches of a host test went into 1.6.3-9).
	waydroid) run waydroid-clean sh -c '[ -e hybris/mw/waydroid/upstream/.git ] || { echo "hybris/mw/waydroid/upstream is not checked out: git -C hybris/mw/waydroid submodule update --init"; exit 1; }; git -C hybris/mw/waydroid/upstream checkout -q -f 1.6.3 && git -C hybris/mw/waydroid/upstream clean -fdxq'
	          run waydroid-patch sh -c 'cd hybris/mw/waydroid && for p in $(sed -n "s/^Patch[0-9]*:[[:space:]]*//p" rpm/waydroid.spec); do echo "applying $p"; git -C upstream apply "../rpm/$p" || exit 1; done'
	          run waydroid $BP -o -N --mw=waydroid --spec=rpm/waydroid.spec
	          run waydroid-reset sh -c 'git -C hybris/mw/waydroid/upstream checkout -q -f 1.6.3 && git -C hybris/mw/waydroid/upstream clean -fdxq' ;;
	# Waydroid's window (in the image too): the sailfishos-open/waydroid-runner fork at
	# hybris/mw/waydroid-runner, branch pdx246-0.3.1 = 0.3.1 plus the background mode (Android keeps
	# running when the window is closed, or stops with it as set in Settings > Apps > Waydroid), app
	# launching (Android apps' launchers, notification taps) and Android's setup at the first start.
	# -N: the version comes from the spec; upstream's tags would make it 0.3.1.
	runner) run runner $BP -o -N --mw=waydroid-runner --spec=rpm/waydroid-runner.spec ;;
	# Android parts that Waydroid mounts over its images (a window per Android app), built from
	# source in a LineageOS 20 tree; the repo holds the binaries (see its README).
	waydroid-overlay) run waydroid-overlay $BP -o -N --mw=waydroid-overlay-pdx246 --spec=rpm/waydroid-overlay-pdx246.spec ;;
	g) run g $BP -g ;;                      # droidmedia, gst-droid
	imgboot) run imgboot $BP -o -N --mw=droid-hal-img-boot-pdx246 ;;
	v) run v-config config_in
	   run v $BP -v ;;                      # droid-hal-version-pdx246
	i) # The image (mic, LVM). The kickstart names the port's package repository (droid-config's
	   # ssu feature adaptation-community); build_packages.sh -i adds droid-local-repo under the
	   # same repository name, and mic keeps only the first of the two. Drop the server's line,
	   # so that the image takes the port's packages from droid-local-repo, as built.
	   ks=$ANDROID_ROOT/hybris/droid-configs/installroot/usr/share/kickstarts/Jolla-@RELEASE@-$DEVICE-@ARCH@.ks
	   sed -i "/^repo --name=adaptation-community-$DEVICE-@RELEASE@ --baseurl=https:/d" "$ks" &&
		! grep -q "^repo --name=adaptation-community-$DEVICE-@RELEASE@ " "$ks" ||
		{ echo "=== step i: cannot drop the server's repository from $ks"; exit 1; }
	   run i $BP -i ;;
	*) echo "unknown step $step"; exit 2 ;;
	esac
done
echo "=== all requested steps done: $*"
