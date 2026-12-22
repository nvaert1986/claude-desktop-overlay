# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# A version bump of ::gentoo's dev-util/claude-code-2.1.341 ebuild, kept
# functionally identical so that switching between the two repositories
# changes nothing but the binary. files/managed-settings-native.json is
# ::gentoo's file, byte for byte.
#
# Claude Code's official install method is a curl|bash script that reads
# the version from the release bucket, fetches that version's manifest.json
# and downloads one self-contained `claude` binary (a Bun single-file
# executable) for the platform. manifest.json lists the SHA256 and size of
# every binary and is signed (manifest.json.sig) by the same key as Claude
# Desktop's APT repository (fingerprint 31DD DE24 DDFA B679 F42D 7BD2 BAA9
# 29FF 1A7E CACE); the README describes how to verify a new version against
# it before bumping.
GCS_BUCKET="https://downloads.claude.ai/claude-code-releases"

DESCRIPTION="Claude Code - an agentic coding tool by Anthropic"
HOMEPAGE="https://claude.com/product/claude-code"
SRC_URI="
	amd64? (
		elibc_glibc? ( ${GCS_BUCKET}/${PV}/linux-x64/claude -> claude-amd64-glibc-${PV} )
		elibc_musl?  ( ${GCS_BUCKET}/${PV}/linux-x64-musl/claude -> claude-amd64-musl-${PV} )
	)
	arm64? (
		elibc_glibc? ( ${GCS_BUCKET}/${PV}/linux-arm64/claude -> claude-arm64-glibc-${PV} )
		elibc_musl?  ( ${GCS_BUCKET}/${PV}/linux-arm64-musl/claude -> claude-arm64-musl-${PV} )
	)"
S="${WORKDIR}"

# Usable only with a paid subscription or API account, under Anthropic's
# commercial terms; see HOMEPAGE. Same licence as in ::gentoo.
LICENSE="all-rights-reserved"
SLOT="0"
KEYWORDS="~amd64 ~arm64"
IUSE="cpu_flags_x86_avx cpu_flags_x86_avx2"
# As in ::gentoo: the amd64 binary needs a CPU with AVX and AVX2.
REQUIRED_USE="amd64? ( cpu_flags_x86_avx cpu_flags_x86_avx2 )"
RESTRICT="bindist mirror strip"

# DT_NEEDED of the glibc binaries (2.1.355, amd64 and arm64): libc, libm,
# libpthread, libdl, librt and the dynamic loader only, all @system (newest
# symbol version GLIBC_2.26). The musl binaries need only the musl libc.
# ripgrep is bundled in the binary; ::gentoo depends on the system copy as
# well, which the binary falls back to with USE_BUILTIN_RIPGREP=0.
RDEPEND="sys-apps/ripgrep"

QA_PREBUILT="opt/bin/claude"

src_compile() {
	# Nothing to compile: the downloaded file is the program.
	:
}

src_install() {
	# The downloaded binary is all there is: no docs, no data files.
	exeinto /opt/bin
	newexe "${DISTDIR}/${A[0]}" claude

	# Turns off the self-updater and the "install to ~/.local" nag, and makes
	# Claude Code use the system certificate store.
	insinto /etc/${PN}
	newins "${FILESDIR}/managed-settings-native.json" managed-settings.json
}

pkg_postinst() {
	if ! grep -q DISABLE_INSTALLATION_CHECKS /etc/claude-code/managed-settings.json; then
		ewarn "Ensure you run etc-update or dispatch-conf before executing claude."
		ewarn "Failure to properly integrate changes to /etc/claude-code/managed-settings.json"
		ewarn "may lead to claude installing itself to your homedir without asking."
	fi
}
