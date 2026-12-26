# linuwu-sense-dkms

Arch/CachyOS package for the [Linuwu-Sense](https://github.com/0x7375646F/Linuwu-Sense)
Acer WMI kernel module, built via DKMS.

## Install

```bash
makepkg -si
```

That's it. Requires the headers for your kernel (`linux-headers`,
`linux-cachyos-headers`, etc.).

DKMS rebuilds the module automatically on every kernel update — the `dkms`
package ships the pacman hooks that handle it. Nothing else to configure.

## Check status

```bash
linuwu-sense-check.sh
```

## Uninstall

```bash
sudo pacman -R linuwu-sense-dkms
```

## Local patch

`prepare()` rewrites three `strncpy()` call sites to `memcpy()`.

Kernel 7.2 **removed** `strncpy()` from the kernel-internal headers — it is
gone, not merely deprecated, so adding `<linux/string.h>` does not help.

`memcpy()` is the correct swap here, not `strscpy()`:

- these call sites pass *bytes to copy*, not the destination size, so
  `strscpy()` would truncate by one;
- `strscpy()` stops at the first NUL, leaving the last byte uninitialised,
  whereas `strncpy()` zero-padded.

`memcpy()` preserves the existing behaviour exactly. A second patch guards
`buf[len-1]` against a zero-length sysfs write.

Upstream has not fixed this as of `73a25ec`, which is why `source=` pins that
commit. To move upstream, bump **both** `_commit` and the matching suffix in
`pkgver`, then rebuild — if the patch ever stops applying, the build prints a
`WARNING` instead of silently skipping.
