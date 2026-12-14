# Open a Linux LUKS disk on macOS

For the external disks that Linux mounts with `~/bin/luks_mount.sh`
(`storage_b`, `storage_c`): LUKS on the whole disk, no partition table, ext4
inside. This is LUKS, not gocryptfs.

macOS reads neither LUKS nor ext4, so `luks_mount.sh` does not work there.
`anylinuxfs` starts a small Linux VM, unlocks the disk in it and shows the
files under `/Volumes` over NFS. It needs an Apple Silicon Mac.

When macOS says that the disk is not readable, choose **Ignore**, never
**Initialize**: it can destroy the data.

## Install (once)

It is a third-party Homebrew tap.

```bash
brew tap nohajc/anylinuxfs
brew trust nohajc/anylinuxfs
brew install anylinuxfs
```

## Mount read-only

Find the disk. The number can change each time it is plugged in. The examples
below use `disk13`.

```bash
diskutil list external physical
```

Check that it is LUKS: the list must show `crypto_LUKS` for the disk.

```bash
sudo anylinuxfs list
```

Mount it. The command asks for the Mac `sudo` password, then for the LUKS
passphrase. Run it in a normal terminal, not in an AI agent chat.

```bash
sudo anylinuxfs /dev/disk13 -o ro --ignore-permissions
```

The files are in `/Volumes/<disk label>`, for example `/Volumes/storage_b`.

```bash
ls -al /Volumes/storage_b
```

## Unmount

Do this before you unplug the cable.

```bash
anylinuxfs unmount
```

Check that nothing is left mounted (no output means unmounted):

```bash
anylinuxfs status
```

## Why `--ignore-permissions`

The files belong to the Linux user with uid 1000. The macOS user has another
uid (502 here), so without the option folders with mode `drwx------` or
`drwxr-x---` are closed.

With the option the VM reads everything as root and the files look like yours.
It does not change the permissions on the disk. While the disk is mounted, other
users of the Mac may be able to read the files too.

For one quick look without a new mount:

```bash
sudo ls -al /Volumes/storage_b/<folder>
```

Do not fix the access with `chmod` or `chown`: on a read-write mount that
changes the permissions for Linux too.

## LUKS passphrase

On Linux `luks_mount.sh` reads it from a GPG file, `mount_dev_nvme*.enc` in
`.gnupg/mount/`. See `readmes/others/mount_yubikey_enc.md`. On macOS type it at
the prompt.

## Problems

| Problem | Fix |
| --- | --- |
| macOS refuses access to the disk | Give the terminal Full Disk Access in System Settings |
| Unmount says the disk is busy | Close its Finder windows and leave the folder in every terminal (`cd ~`) |
| The VM stays on after the unmount | `anylinuxfs stop` |
| There is a gocryptfs folder inside (it has `gocryptfs.conf`) | `gocryptfs -ro <folder> <empty folder>` |

## Checked

2026-12-14, macOS 27.0.1, `anylinuxfs` 0.21.1, 1 TB NVMe in a USB case:
the read-only mount and the unmount worked. `--ignore-permissions` comes from
the `anylinuxfs` help and source code and is not confirmed on this disk yet.

Docs: <https://github.com/nohajc/anylinuxfs>
