# macOS settings

- `home/` — user dotfiles. Restore with `source create_links` (see repo root README).
- `system/` — copies under `etc/` for `/etc`. Restore with `sudo cp`, not
  symlinks. See `system/README.md`.

## LaunchAgents are not here

`~/Library/LaunchAgents/*.plist` is not backed up in this tree. `create_links`
does not touch it. The plist is generated on the machine.

On a new Mac, run the installer. Do not copy a plist from git into
`~/Library/LaunchAgents`.

| Job | Installer |
| --- | --- |
| `com.idachev.sync-laptop-osx` | `~/bin/sync_laptop_osx_agent.sh install` |
| `com.idachev.gocryptfs-storage-private-docs` | `~/bin/gocryptfs_storage_private_docs_osx.sh agent-install` |
| `com.idachev.nasa-photos` | `~/develop/personal/nasa-photos/agent_osx.sh install` |
| `com.idachev.worca-ui` | `~/bin/worca_ui_agent.sh install` |
| `com.idachev.zerotier-watchdog` (LaunchDaemon, root) | `sudo ~/bin/zerotier_watchdog_osx.sh install` |
| `com.idachev.mac-lid-lock` | `~/bin/mac_lid_lock.sh install` |
| `com.idachev.battery-alert` | `~/bin/mac_battery_alert.sh install` |
| `com.mony.fixcyr` | No longer used: do not install. Karabiner switches the layout (see below) |

More detail: `readmes/others/sync_laptop_osx.md`,
`readmes/others/gocryptfs_storage_private_docs_osx.md`,
`~/develop/personal/nasa-photos/README.md`.

`com.idachev.worca-ui` keeps the worca web UI on `http://localhost:4317`
from login and restarts it after a crash. `worca ui stop` stops it only for
about 10 seconds. Use `worca_ui_agent.sh uninstall` to stop it for good and
`worca_ui_agent.sh restart` instead of `worca ui restart`.

## Lock on lid close and on idle

With `pmset -a disablesleep 1` (see `mac_force_unsleep.sh`) a lid close does
not sleep the Mac, so macOS does not lock it. `com.idachev.mac-lid-lock` runs
`mac_lid_lock`, built from `mac_lid_lock.c` by the installer. It listens for
the IOKit lid event (`kIOPMMessageClamshellStateChange`) and also reads
`AppleClamshellState` every 5 s as a backup. On an open-to-closed change it
runs `pmset displaysleepnow`. This locks only when System Settings > Lock
Screen asks for the password immediately; `mac_lid_lock.sh status` checks it.
The Mac keeps running. Log: `~/Library/Logs/mac-lid-lock.log`.
`displaysleepnow` turns off every display, an external one too. When you work
with the lid closed on an external display, run `mac_lid_lock.sh pause`, and
`mac_lid_lock.sh resume` after. The pause stays after a reboot.
The log keeps the last 180 days: at start and on every lid change the program
cuts the older lines.

The same program also locks after 5 minutes without keyboard, mouse or
trackpad input. It checks on the same 5 s poll and locks once per idle period
(`idle for 5 minutes, lock` in the log). It does not lock while an output
audio device is running or while an app prevents idle display sleep (video
players do). If a check fails with an error, it counts as active media, so the
program does not lock. `mac_lid_lock.sh pause` stops the lock on lid close
only; the idle lock stays on. After you change `mac_lid_lock.c`, run
`mac_lid_lock.sh install` again to rebuild it.

On a new Mac:

1. Turn off sleep, lid close included: `sudo ~/bin/mac_force_unsleep.sh`
   (it sets `sleep 0` and `disablesleep 1`). `mac_force_sleep.sh` sleeps the
   Mac once with a lid close when you need it.
2. System Settings > Lock Screen > Require password after screen saver
   begins or display is turned off > Immediately.
3. `~/bin/mac_lid_lock.sh install` (needs the Xcode Command Line Tools for
   `clang`).
4. `~/bin/mac_lid_lock.sh status` must exit 0, then close the lid once and
   check for `lid closed, lock` in the log.

## Black built-in display next to an external one

macOS cannot turn off only one display. `~/bin/mac_builtin_blank.sh start`
runs `mac_builtin_blank`, built from `mac_builtin_blank.swift`, which covers the
built-in display with a black window while an external display is connected.
Move the pointer onto the built-in display to see it. It goes black again 5 s
after the pointer leaves; `start 30` makes that 30 s. Without an external
display, or with mirroring, nothing is covered. `stop` shows the display again
and `status` tells if it runs. It is not a LaunchAgent: run `start` again after
a login or a reboot.

## Low battery dialog

`com.idachev.battery-alert` runs `mac_battery_alert.sh run`. It reads
`pmset -g batt` every 60 s. When the level drops below 60%, it shows a dialog.
After that, one more dialog comes at each 5% step down (55, 50, 45 ...). A
dialog comes only on a check where the level is lower than on the check
before. When the level rises 2% or more above its lowest value, the steps
start again from 60%. So a weak charger that cannot hold the level still gets
dialogs. A new dialog closes the one before. The state is kept in
`~/Library/Application Support/battery-alert/state`. Log:
`~/Library/Logs/battery-alert.log`. Check with `mac_battery_alert.sh status`.
`mac_battery_alert.sh test-dialog` shows one dialog now.

## ZeroTier watchdog

`com.idachev.zerotier-watchdog` is a root LaunchDaemon, so it is not a
LaunchAgent. It reads `zerotier-cli info` every 30 s. When the state is not
`ONLINE` (`TCP_FALLBACK` counts as online) for 60 s, it runs
`launchctl kickstart -k system/com.zerotier.one`. It waits twice as long
before each next restart, up to 5 min, and stops when ZeroTier is `ONLINE`.
It does not restart while the Mac has no default route. Log:
`/var/log/zerotier-watchdog.log`. Check with `zerotier_watchdog_osx.sh status`.
The installer copies the script to `/usr/local/bin`, because launchd must not
run a user-writable file as root. Linux has its own version in
`settings/linux/root/zerotier-watchdog.sh`.

## Claude Code caffeinate stub

Claude Code keeps the Mac awake (`caffeinate -i -t 300`) and has no
off switch. The macOS `claude` function prepends a no-op `PATH` stub
so idle sleep works again. See `readmes/others/claude-caffeinate-stub.md`.

## Supacode

`home/create_links` links `~/.config/supacode` to
`~/bin/settings/osx/home/config/supacode`, like the other macOS configs.
The directory's `.gitignore` allows only `config.json` (application preferences
and shortcut overrides), `config.ghostty` (terminal settings and physical-key
bindings), and `.gitignore` itself.

`routes.json` contains machine-local repository paths; `repos.json` stores
repository-specific settings; `agents.json` reflects locally installed agent
integrations. These files, `.relocated`, corrupt backups, and new unknown files
stay local and are ignored. Existing local files must be backed up before
replacing a real `~/.config/supacode` directory with the symlink. The general
`link` helper asks to remove an existing directory; do not discard local state
when restoring on another Mac.

Supacode also reads the shared `~/.config/ghostty` config. Its own
`config.ghostty` loads afterward with the current `mergeAfterDefault` setting.
Application changes to tracked preferences appear as ordinary git changes.
Review script fields and paths in `config.json` before committing future edits.

### The Fork

The app is built from the fork `git@github-idachev:idachev/supacode.git`,
branch `idachev-supacode`, not from the Homebrew cask. The cask is the upstream
release: it does not have the fork's changes, and from 0.11.0 a release build
asks for a license after five local worktrees. Do not install the `supacode`
cask; `brew upgrade` would replace the fork with the upstream app. The fork's
own notes are in `docs/fork.md` in that repo.

First build on a Mac with Xcode:

1. Clone with submodules into `~/develop/github/supabitapp/supacode`:
   `git clone --recursive -b idachev-supacode git@github-idachev:idachev/supacode.git`.
   Add upstream for later merges:
   `git remote add upstream https://github.com/supabitapp/supacode.git`.
2. Finish the Xcode setup once:
   `sudo xcodebuild -license accept`, `sudo xcodebuild -runFirstLaunch`,
   `sudo xcodebuild -downloadComponent MetalToolchain`.
3. `mise install`, then `make doctor`. It prints the fix for each missing
   prerequisite.
4. Optional, but keeps macOS permissions across rebuilds: create a
   self-signed Code Signing certificate and a gitignored `Local.mk` with its
   SHA-1. See "Stable Code Signing For Dev Builds" in `docs/fork.md`.
5. `make install-dev-build`. It builds the Debug app (no license check) and
   copies it to `/Applications/supacode.app`. Restart Supacode.

Rebuild after new commits: `git pull`, `git submodule update --init --recursive`,
`make install-dev-build`, then restart Supacode. Terminal sessions run in zmx
and survive the restart. Log every build to a file under `tmp/claude-logs/`.

A Mac without Xcode (Command Line Tools are not enough) gets the app built on
another Mac. On the Mac with the build, after `make build-app`:

```bash
rsync -a --delete .build/DerivedData/Build/Products/Debug/supacode.app/ <host>:supacode-new/Supacode.app/
```

On the target: quit Supacode, move `/Applications/Supacode.app` to a backup,
move `~/supacode-new/Supacode.app` to `/Applications`, open it. A build signed
with the `Local.mk` certificate stays valid on the other Mac, and `rsync`
adds no quarantine flag.

## Karabiner: Caps Lock Switches The Layout

Caps Lock switches between `U.S.` and `Bulgarian - Phonetic` at once. The
macOS switch waits for the key release and is slow. A Karabiner-Elements rule
does the switch itself, with no helper process:

- current layout `com.apple.keylayout.US` -> select
  `com.apple.keylayout.Bulgarian-Phonetic` (`input_source_if` +
  `select_input_source`);
- any other layout -> select `com.apple.keylayout.US`.

This replaced `fix-cyr` on 2026-11-09. `fix-cyr` reads F18 through an event
tap, and macOS sends no keys to event taps while an app holds Secure Input
(for example the LastPass password field in Chrome). Karabiner grabs the
keyboard at a lower level, so the rule keeps working there.

`home/create_links` links `~/.config/karabiner` to
`~/bin/settings/osx/home/config/karabiner`. Karabiner supports a symlinked
directory, not a symlinked `karabiner.json`. Only `karabiner.json` is in git;
`automatic_backups` and `assets` stay local.
`karabiner.json` holds the Caps Lock rule, the `` ` `` key as Hyper, and
`keyboard_type_v2 = iso`. Change the keyboard type on a Mac with an ANSI
keyboard. Karabiner reloads the file by itself after `git pull`; no restart.

On a new Mac:

1. Install Karabiner-Elements (`brew_install_all_goodies.sh` has it). It asks
   for the `sudo` password.
2. Run `source ~/bin/settings/osx/home/create_links` before Karabiner first
   starts, or back up and remove its own `~/.config/karabiner` first.
3. Open Karabiner-Elements and allow the driver extension and Input Monitoring.
4. Enable `U.S.` (not `ABC`) and `Bulgarian - Phonetic` in Keyboard -> Input
   Sources. The rule matches the input source IDs exactly. Check with
   `defaults read com.apple.HIToolbox AppleEnabledInputSources`.
5. Keyboard -> Input Sources -> turn off "Use Caps Lock to switch...".
6. Keyboard -> Input Sources -> turn off "Automatically switch to a document's
   input source". With it on, an Open/Save dialog (for example New Folder in a
   Supacode folder picker) puts the layout back to Bulgarian right after a
   switch to U.S., even from the menu bar. Seen on macOS 27.0.1. With it off,
   there is one layout for all apps. Check that
   `defaults read com.apple.HIToolbox AppleGlobalTextInputProperties` shows
   `TextInputGlobalPropertyPerContextInput = 0`.
7. If an older `fix-cyr` setup left the agent running, stop it and keep it off at login:
   `launchctl bootout gui/$(id -u)/com.mony.fixcyr` and
   `launchctl disable gui/$(id -u)/com.mony.fixcyr`. Check that
   `launchctl print-disabled gui/$(id -u)` shows `"com.mony.fixcyr" => disabled`.
8. Press Caps Lock: the menu bar flag changes. `hidutil property --get UserKeyMapping`
   should print `(null)`; a value there is an old remap.

Who holds Secure Input right now, with the user of each process (no output
means nobody):

```bash
ioreg -l -w 0 | command grep -o '"kCGSSessionSecureInputPID"=[0-9]*' | command cut -d= -f2 | sort -u |
  while read -r p; do ps -o pid=,user=,comm= -p "$p"; done
```

`ioreg` lists all login sessions. A process of another user, for example a
`SecurityAgent` left in a second account, does not hold it in your session.

The `` ` `` key as Hyper does nothing by itself. Raycast holds the
Hyper+key hotkeys that open Supacode and the other apps. Raycast keeps its
settings in encrypted databases keyed to the Mac's keychain, so copying
`~/Library/Application Support/com.raycast.macos` does not work. Move them
with Raycast Settings -> Advanced -> Export, then Import on the new Mac.
Keep the `.rayconfig` file out of git: it can hold snippets, quicklinks and
extension preferences.

`fix-cyr` is no longer used and was removed from `~/bin` on 2026-12-01. Its
own repository is `~/develop/mentorano/fix-cyr`; use `uninstall.sh` from there
to remove an old install.
