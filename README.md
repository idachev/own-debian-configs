# own-debian-configs
My own debian scripts and configs

It should be cloned into ~/bin
```
cd ~/

mkdir bin

cd bin

git clone https://github.com/idachev/own-debian-configs.git .
```

# Setup home dir
To install all the bash/zsh and other programs settings in a clean debian/ubuntu/mint call
```
cd settings/linux/home

source create_links

ln -s ~/.ssh/id_rsa ~/.local_ssh_key
```

On macOS:
```
cd settings/osx/home

source create_links

ln -s ~/.ssh/id_rsa ~/.local_ssh_key
```

# Setup macOS system (/etc)
Copies of machine-level configs (sshd drop-ins, etc.). Restore with `sudo cp`,
do not symlink into `/etc`.

See `settings/osx/system/README.md`.

LaunchAgent plists (`~/Library/LaunchAgents`) are not in `settings/osx`.
Restore each job with its installer. See `settings/osx/README.md`.
That file also has the steps to keep the Mac awake with the lid closed and
still lock the screen on lid close and after 5 minutes idle (`mac_lid_lock.sh`).


To add specifics only to the local shell config use:
```
~/.localrc
```

# Setup root home dir
To do this for the root home:
```
sudo -i

cd /home/<username>/bin/settings/linux/root

source create_links
```

See `settings/linux/root/README.md` for additional root setup, e.g. the
ZeroTier DNS fix for new machines joined to a ZeroTier network with managed DNS,
the ZeroTier watchdog that restarts `zerotier-one` when the OPNsense overlay
probe fails, and the WiFi watchdog that reconnects WiFi when NetworkManager
leaves it disconnected.

# Install all goodies
To install all useful programs on debian/ubuntu/mint call
```
apt_install_all_goodies.sh
```

CLI-only (Ubuntu 24.04):
```
apt_install_no_gui_noble.sh
```

On macOS (Homebrew + SDKMAN + nvm + rustup, safe to re-run):
```
./brew_install_no_gui.sh
```
CLI + GUI casks:
```
./brew_install_all_goodies.sh
```
GUI casks: Postman, Calibre, Thunderbird, Telegram, Slack, KeePassXC, JetBrains
Toolbox, LinearMouse (scroll/trackpad tuning), Karabiner-Elements (remaps, Hyper
Key, input switcher), Supacode, Ente Auth (2FA), Opera, Dropbox, AnyDesk,
Rectangle and AltTab (windows). Each entry in `brew_install_all_goodies.sh` has a
comment saying why it is there.

Docker Desktop and macFUSE may ask for a sudo password. Java 21 / Maven / Gradle come from SDKMAN, Node LTS from nvm, Rust from rustup.

Rectangle, AltTab, LinearMouse, Karabiner-Elements and AnyDesk need Accessibility
/ Input Monitoring permissions on first launch.

# Claude Code (macOS)

Claude Code spawn()s `caffeinate -i -t 300` for the whole session. There
is no official setting to disable it, so a live `claude` holds the Mac
awake (idle sleep and often lid-close). The macOS `claude` function
prepends `claude-caffeinate-stub/` to `PATH` so Claude hits a no-op;
`/usr/bin/caffeinate` stays real for other commands.

See `readmes/others/claude-caffeinate-stub.md`.

`cc-sessions-supacode` lists the running Claude Code sessions and
focuses the Supacode pane of the chosen one; a background session gets
a new Supacode tab with `claude attach`.

See `readmes/others/cc-sessions-supacode.md`.

# rsync_from

`rsync_from.sh` pulls `~/develop/personal/` from another machine over SSH.
Without `doit` it is a dry-run. An exclude file is optional and is not
shipped with the script.

See `readmes/others/rsync_from.md`.

# Linux LUKS disk on macOS

`luks_mount.sh` is for Linux only. On a Mac `anylinuxfs` opens the same
disks read-only.

See `readmes/others/luks_disk_on_macos.md`.

# Custom Settings

## Terminal Profiles

Check `settings/linux/home/_manual_/gnome-terminal`

# External Tools

> Some of the tools are extracted in ~/lib/bin

* https://github.com/so-fancy/diff-so-fancy
* https://github.com/junegunn/fzf
* https://github.com/rupa/z
* https://github.com/eza-community/eza
* https://github.com/sharkdp/fd?tab=readme-ov-file
* https://github.com/phiresky/ripgrep-all
* https://github.com/BurntSushi/ripgrep
* https://github.com/unixorn/fzf-zsh-plugin?tab=readme-ov-file
* https://github.com/5hubham5ingh/js-util - build for local machine
