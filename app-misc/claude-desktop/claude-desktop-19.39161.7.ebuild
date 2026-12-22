# Copyright 2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# The Chromium locale paks shipped in usr/lib/claude-desktop/locales/ of
# the 19.39161.7 deb (en-US is always kept by chromium_remove_language_paks).
CHROMIUM_LANGS="af am ar bg bn ca cs da de el en-GB es es-419 et fa fi fil fr
	gu he hi hr hu id it ja kn ko lt lv ml mr ms nb nl pl pt-BR pt-PT ro ru sk
	sl sr sv sw ta te th tr uk ur vi zh-CN zh-TW"

inherit chromium-2 linux-info optfeature unpacker xdg

# Anthropic publishes Claude Desktop for Linux only as .deb/.rpm through its
# own signed APT/YUM repositories. The APT pool keeps every release (83
# versions at 19.39161.7), so the pool path is stable and versioned. The
# dists/stable/Release file is signed (Release.gpg) with the key embedded in
# the deb's postinst (fingerprint 31DD DE24 DDFA B679 F42D 7BD2 BAA9 29FF 1A7E
# CACE); the README describes how to verify a new version against it before
# bumping.
BASE_URI="https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/${PN}"

DESCRIPTION="Desktop application for Claude.ai"
HOMEPAGE="https://claude.ai/download"
SRC_URI="
	amd64? ( ${BASE_URI}/${PN}_${PV}_amd64.deb -> ${P}-amd64.deb )
	arm64? ( ${BASE_URI}/${PN}_${PV}_arm64.deb -> ${P}-arm64.deb )
"
S="${WORKDIR}"

# usr/share/doc/claude-desktop/copyright marks the app itself Proprietary
# (no licence text is shipped, same as ::gentoo's dev-util/claude-code) and
# Electron Expat. Bundled third-party parts:
#   Chromium (LICENSES.chromium.html)        -> BSD and the rest it lists
#   resources/virtiofsd                      -> Apache-2.0 BSD (LICENSE files)
#   app.asar.unpacked/.../github-mcp-server  -> MIT
LICENSE="all-rights-reserved Apache-2.0 BSD MIT"
SLOT="0"
KEYWORDS="-* ~amd64 ~arm64"
IUSE="cowork"

# Cowork boots its agent VM from a raw (format=raw) pflash image found at
# /usr/share/OVMF or /usr/share/AAVMF. Gentoo's sys-firmware/edk2 builds
# the x86_64 OVMF_CODE.fd as raw, but its aarch64 firmware only as qcow2,
# which the helper cannot use, so Cowork is amd64-only here.
REQUIRED_USE="cowork? ( amd64 )"

# Prebuilt proprietary binaries: never strip them, there is no test suite,
# and nothing grants a redistribution right, so keep the deb off Gentoo
# mirrors and out of any binhost handed to third parties.
RESTRICT="bindist mirror strip test"

# Derived from the DT_NEEDED sets of every ELF in the deb, on both amd64 and
# arm64 (identical apart from the loader), not from the deb's Depends field:
#
#   libX11 libXcomposite libXdamage libXext libXfixes libXrandr -> x11-libs/*
#   libasound.so.2                     -> media-libs/alsa-lib
#   libatk-1.0 libatk-bridge-2.0 libatspi -> app-accessibility/at-spi2-core:2
#   libcairo.so.2                      -> x11-libs/cairo
#   libcups.so.2                       -> net-print/cups
#   libdbus-1.so.3                     -> sys-apps/dbus
#   libexpat.so.1                      -> dev-libs/expat
#   libgbm.so.1                        -> media-libs/mesa
#   libgio/libglib/libgobject-2.0      -> dev-libs/glib:2
#   libgtk-3.so.0                      -> x11-libs/gtk+:3
#   libnspr4.so                        -> dev-libs/nspr
#   libnss3 libnssutil3 libsmime3      -> dev-libs/nss
#   libpango-1.0.so.0                  -> x11-libs/pango
#   libpipewire-0.3.so.0               -> media-video/pipewire
#                                         (claude-native-binding.node)
#   libudev.so.1                       -> virtual/libudev
#   libxcb.so.1                        -> x11-libs/libxcb
#   libxkbcommon.so.0                  -> x11-libs/libxkbcommon
#
# libffmpeg.so, libvulkan.so.1 and libvk_swiftshader.so are bundled next to
# the main binary. libstdc++/libgcc_s (node-pty, every binary) are @system.
#
# The bundled resources/virtiofsd also links libseccomp and libcap-ng, but
# the app only runs it on Ubuntu 22.04; everywhere else it insists on the
# system virtiofsd (/usr/libexec/virtiofsd), so those two are left out.
#
# dlopen()ed or shelled out to, so in no DT_NEEDED entry; each one is also in
# the deb's Depends:
#
#   libsecret-1.so.0     -> app-crypt/libsecret (Electron safeStorage)
#   libnotify.so.4       -> x11-libs/libnotify
#   libdrm, libxcb-dri3  -> x11-libs/libdrm, x11-libs/libxcb
#   libXtst              -> x11-libs/libXtst
#   libuuid              -> sys-apps/util-linux
#   xdg-open             -> x11-misc/xdg-utils (opens links and sign-in)
#   xdg-desktop-portal + a backend, for the file chooser and screen capture
#   gio trash            -> dev-libs/glib (already above)
#
# The statically linked Go helpers (cowork-linux-helper, github-mcp-server)
# read /etc/ssl/certs/ca-certificates.crt, hence app-misc/ca-certificates.
#
# Cowork: app.asar hardcodes /usr/bin/qemu-system-x86_64, the firmware list
# /usr/share/OVMF/OVMF_CODE{_4M,}.fd and /usr/libexec/virtiofsd or
# /usr/bin/virtiofsd. The deb Recommends qemu-system-x86, ovmf and virtiofsd.
RDEPEND="
	app-accessibility/at-spi2-core:2
	app-crypt/libsecret
	app-misc/ca-certificates
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	dev-libs/nss
	media-libs/alsa-lib
	media-libs/mesa
	media-video/pipewire
	net-print/cups
	sys-apps/dbus
	sys-apps/util-linux
	sys-apps/xdg-desktop-portal
	|| (
		kde-plasma/xdg-desktop-portal-kde
		sys-apps/xdg-desktop-portal-gtk
		sys-apps/xdg-desktop-portal-gnome
	)
	virtual/libudev
	x11-libs/cairo
	x11-libs/gtk+:3
	x11-libs/libdrm
	x11-libs/libnotify
	x11-libs/libX11
	x11-libs/libxcb
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libxkbcommon
	x11-libs/libXrandr
	x11-libs/libXtst
	x11-libs/pango
	x11-misc/xdg-utils
	cowork? (
		app-emulation/qemu[qemu_softmmu_targets_x86_64]
		app-emulation/virtiofsd
		|| (
			sys-firmware/edk2[qemu_softmmu_targets_x86_64]
			sys-firmware/edk2-bin[qemu_softmmu_targets_x86_64]
		)
	)
"

QA_PREBUILT="usr/lib/${PN}/*"

pkg_setup() {
	chromium_suid_sandbox_check_kernel_config

	if use cowork; then
		# The app reports "vhost_vsock_module_missing" or
		# "kvm_permission_denied" and leaves Cowork off without these.
		CONFIG_CHECK="~KVM ~VHOST_VSOCK"
		ERROR_KVM="CONFIG_KVM (plus KVM_INTEL or KVM_AMD) is required for the Cowork VM."
		ERROR_VHOST_VSOCK="CONFIG_VHOST_VSOCK is required for the Cowork VM to talk to its guest."
		linux-info_pkg_setup
	fi
}

src_prepare() {
	default

	pushd usr/lib/${PN}/locales >/dev/null || die
	chromium_remove_language_paks
	popd >/dev/null || die

	# The lintian override is Debian-only.
	rm -r usr/share/lintian || die
}

src_install() {
	local dir=/usr/lib/${PN}

	# Keep upstream's layout under /usr/lib/claude-desktop as-is: the GNOME
	# search provider's D-Bus service and the ccd link target hardcode it.
	# cp instead of doins -r, which would drop the exec bits of the ELF
	# helpers under resources/. The deb's usr/bin symlink is redone by dosym.
	# resources/hidden-gpu-drivers/ holds one-line text files named after GPU
	# drivers, not libraries: the app points the loader at them to keep those
	# drivers from loading while hardware acceleration is off.
	mkdir -p "${ED}"/usr || die
	cp -r usr/lib "${ED}"/usr/ || die
	insinto /usr/share
	doins -r usr/share/{applications,icons,pixmaps}

	# Electron's SUID sandbox helper, used only when unprivileged user
	# namespaces are unavailable. Upstream ships it 4755; 4711 like ::gentoo's
	# app-editors/vscode, since nobody needs to read it.
	fperms 4711 ${dir}/chrome-sandbox

	dosym -r ${dir}/${PN} /usr/bin/${PN}

	# The deb's postinst copies these out of resources/ at configure time.
	# Installing them directly keeps them owned by the package instead.
	insinto /usr/share/gnome-shell/search-providers
	doins usr/lib/${PN}/resources/gnome-search-provider/com.anthropic.Claude.search-provider.ini
	insinto /usr/share/dbus-1/services
	doins usr/lib/${PN}/resources/gnome-search-provider/com.anthropic.Claude.SearchProvider.service
	insinto /usr/share/mime/packages
	doins usr/lib/${PN}/resources/linux-mime/com.anthropic.Claude.xml

	# postinst links /usr/bin/ccd (the terminal launcher) only when the build
	# ships resources/bin/ccd; 19.39161.7 does not, but later builds may.
	if [[ -x usr/lib/${PN}/resources/bin/ccd ]]; then
		dosym -r ${dir}/resources/bin/ccd /usr/bin/ccd
	fi

	if use cowork; then
		# The VM helper only looks in Debian's /usr/share/OVMF. Point it at
		# Gentoo's raw 2 MiB OVMF build; the 4 MiB one is qcow2 on Gentoo
		# and would not boot through format=raw.
		dosym -r /usr/share/edk2/OvmfX64/OVMF_CODE.fd /usr/share/OVMF/OVMF_CODE.fd
	fi

	# Upstream's licence summary; LICENSES.chromium.html stays where the
	# app ships it.
	dodoc usr/share/doc/${PN}/copyright
}

pkg_postinst() {
	xdg_pkg_postinst

	# Dropped from the deb's postinst on purpose:
	#   * the AppArmor userns profile: it exists for Ubuntu 24.04's
	#     apparmor_restrict_unprivileged_userns, which Gentoo does not set;
	#   * registering the Anthropic APT repo and unattended-upgrades:
	#     Portage handles updates.

	optfeature "storing sign-in tokens in a keyring (KWallet or GNOME Keyring)" virtual/secret-service
	optfeature "the sandbox of Claude Code sessions" "sys-apps/bubblewrap net-misc/socat"
	optfeature "SSH remote sessions" virtual/openssh
	optfeature "the GNOME Shell search provider" dev-libs/gjs

	if use cowork && [[ -z ${REPLACING_VERSIONS} ]]; then
		elog "Cowork runs its agent in a QEMU/KVM VM. It needs the vhost_vsock"
		elog "kernel module loaded and read/write access to /dev/kvm and"
		elog "/dev/vhost-vsock (systemd's udev rules make both 0666):"
		elog
		elog "  modprobe vhost_vsock"
		elog "  echo vhost_vsock > /etc/modules-load.d/vhost_vsock.conf   # systemd"
		elog "  echo 'modules=\"vhost_vsock\"' >> /etc/conf.d/modules     # OpenRC"
	fi
}

pkg_postrm() {
	xdg_pkg_postrm

	# REPLACED_BY_VERSION is set only when this removal is part of an
	# upgrade, so a routine `emerge -u` stays quiet.
	[[ -n ${REPLACED_BY_VERSION} ]] && return

	# Upstream's postrm leaves per-user files alone too.
	elog "Per-user files are not removed. To clear them for a user:"
	elog
	elog "  rm -rf ~/.config/Claude"
	elog "  rm -f ~/.config/autostart/claude-desktop.desktop"
	elog
	elog "It also registers its browser extension host in every Chromium-based"
	elog "browser profile it finds. List those manifests before deleting them:"
	elog
	elog "  find ~/.config -path '*/NativeMessagingHosts/com.anthropic.claude_browser_extension.json'"
}
