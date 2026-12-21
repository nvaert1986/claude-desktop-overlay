# claude-desktop-overlay

A Portage overlay packaging [Claude Desktop](https://claude.ai/download),
Anthropic's desktop application for Claude.ai, for Gentoo Linux. Anthropic
publishes the Linux build only as `.deb`/`.rpm` from its own signed
repositories; this overlay repackages the `.deb`.

| Package | Source | Installs | Notes |
|---|---|---|---|
| `app-misc/claude-desktop` | Official `.deb` from Anthropic's APT pool (amd64, arm64) | `/usr/lib/claude-desktop`, `/usr/bin/claude-desktop`, desktop entry, icons, MIME types | Prebuilt Electron app, proprietary (`all-rights-reserved`) |

## Layout

```
claude-desktop-overlay/
├── metadata/layout.conf
├── profiles/{repo_name,categories}
└── app-misc/claude-desktop/
    ├── claude-desktop-19.39161.4.ebuild
    └── metadata.xml · Manifest
```

## Installing the overlay (as root)

Portage runs as `portage:portage`, so the overlay belongs in the standard
root-owned location, `/var/db/repos/claude-desktop-overlay`, not in a home
directory.

```bash
cat > /etc/portage/repos.conf/claude-desktop-overlay.conf <<'CONF'
[claude-desktop-overlay]
location = /var/db/repos/claude-desktop-overlay
sync-type = git
sync-uri = https://github.com/nvaert1986/claude-desktop-overlay.git
auto-sync = yes
masters = gentoo
priority = 50
CONF

emaint sync -r claude-desktop-overlay
```

`emerge --sync` then keeps it current alongside `::gentoo`.

## Installing claude-desktop

The application is proprietary. Gentoo's default `ACCEPT_LICENSE` only
accepts free licences, so accept `all-rights-reserved` for this one package
(the same licence ::gentoo uses for `dev-util/claude-code`):

```bash
echo 'app-misc/claude-desktop ~amd64' >> /etc/portage/package.accept_keywords/claude-desktop-overlay
echo 'app-misc/claude-desktop all-rights-reserved' >> /etc/portage/package.license/claude-desktop
emerge -av app-misc/claude-desktop
```

Use `~arm64` instead of `~amd64` on arm64.

## USE flags

| Flag | Default | Effect |
|---|---|---|
| `cowork` | off | Pulls in `app-emulation/qemu[qemu_softmmu_targets_x86_64]`, `app-emulation/virtiofsd` and `sys-firmware/edk2` (or `edk2-bin`), and links `/usr/share/OVMF/OVMF_CODE.fd` to Gentoo's OVMF so Cowork can run its agent VM. amd64 only. |

```bash
echo 'app-misc/claude-desktop cowork' >> /etc/portage/package.use/claude-desktop
```

## Runtime notes

- **Dependencies come from the binaries**, not the deb's `Depends:` line:
  every `DT_NEEDED` entry of every ELF in the deb is mapped to a Gentoo
  package, plus the libraries and programs Electron `dlopen()`s or runs
  (`libsecret`, `libnotify`, `xdg-open`, `xdg-desktop-portal`). The full
  table is in the ebuild.
- **Keyring.** Sign-in tokens go through the Secret Service API
  (`libsecret`). On Plasma, KWallet provides it; on GNOME, GNOME Keyring.
  Without either, the app cannot keep you signed in.
- **Sandbox.** Electron uses unprivileged user namespaces
  (`CONFIG_USER_NS`) and falls back to the SUID `chrome-sandbox` helper,
  installed mode 4711. The deb's AppArmor profile is not installed: it only
  exists for Ubuntu 24.04's userns restriction, which Gentoo does not set.
- **Updates come from Portage.** The deb's postinst registers Anthropic's
  APT repository and unattended-upgrades; the ebuild drops that.
- **Optional extras** (listed by `optfeature` after the merge):
  `sys-apps/bubblewrap` + `net-misc/socat` for the sandbox of Claude Code
  sessions, `virtual/openssh` for SSH remote sessions, `dev-libs/gjs` for
  the GNOME Shell search provider.
- **Cowork** needs, beyond `USE=cowork`: KVM and the `vhost_vsock` kernel
  module loaded, and access to `/dev/kvm` and `/dev/vhost-vsock` (systemd's
  udev rules make both world read/write). The app hardcodes Debian's paths:
  `/usr/bin/qemu-system-x86_64` (matches Gentoo),
  `/usr/libexec/virtiofsd` (matches Gentoo) and
  `/usr/share/OVMF/OVMF_CODE{_4M,}.fd`, which Gentoo does not have, hence the
  symlink. Gentoo's 4 MiB OVMF build is qcow2 and the app boots the
  firmware with `format=raw`, so the link points at the raw 2 MiB
  `OVMF_CODE.fd`. Anthropic may still gate Cowork on Linux server-side.
- **Per-user files** stay behind after unmerging (same as the deb):
  `~/.config/Claude`, `~/.config/autostart/claude-desktop.desktop` and the
  `com.anthropic.claude_browser_extension.json` native-messaging manifests
  under the browsers' `NativeMessagingHosts` directories.

## Upgrading

```bash
emaint sync -r claude-desktop-overlay
emerge -avu app-misc/claude-desktop
```

## Bumping the version

New versions come from Anthropic's APT repository. Its `Packages` index
lists every release in the pool; the newest is the highest `Version:`. This
is the same lookup as the vendor's download one-liner, with the
architecture spelled out instead of `dpkg --print-architecture`:

```bash
REPO=https://downloads.claude.ai/claude-desktop/apt/stable
curl -fsS "$REPO/dists/stable/main/binary-amd64/Packages" |
	grep '^Filename: pool/main/c/claude-desktop/claude-desktop_' |
	sort -V | tail -n 1 | cut -d' ' -f2
```

Before bumping, verify the chain of trust and re-check the packaging:

1. `Release` is signed by *Anthropic Claude Code Release Signing*,
   fingerprint `31DD DE24 DDFA B679 F42D 7BD2 BAA9 29FF 1A7E CACE` (the key
   is embedded in the deb's `postinst`). Check it with
   `gpgv --keyring <dearmored key> Release.gpg Release`, then check that the
   `Packages` SHA256 matches `Release` and the deb's SHA256 matches
   `Packages`, for amd64 and arm64.

   Use `Release` + `Release.gpg`, not `InRelease`. Since at least the
   19.39161.4 publication (2026-12-19), gpg reports a BAD signature on
   `InRelease`. Its signature block is a binary signature (sigclass `0x00`)
   over the `Release` text without its final newline. It verifies as a
   detached signature over exactly that, but a clearsigned file needs a
   canonical-text signature (`0x01`). The cleartext is identical to
   `Release`, so the chain is intact; check that it still is.
2. Diff the new deb's `control`, `postinst` and `postrm` against the
   previous one: new `Depends`/`Recommends`, new files copied out of
   `resources/`, a `resources/bin/ccd` launcher (the ebuild links
   `/usr/bin/ccd` when it appears).
3. Re-run the `DT_NEEDED` mapping over every ELF, and re-check the
   hardcoded qemu/OVMF/virtiofsd paths in `resources/app.asar`.
4. Update `CHROMIUM_LANGS` if `usr/lib/claude-desktop/locales/` changed.

```bash
cd app-misc/claude-desktop
git mv claude-desktop-<old>.ebuild claude-desktop-<new>.ebuild
ebuild claude-desktop-<new>.ebuild manifest
```
