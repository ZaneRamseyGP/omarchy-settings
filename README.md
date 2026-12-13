![Omarchy Settings showing the Tokyo Night theme](docs/appearance.png)

# Omarchy Settings

A community-built settings app for [Omarchy](https://omarchy.org/). Find desktop, hardware, and system controls in 17 searchable sections. Preview themes, compare window layouts, and adjust everyday settings in one native Qt Quick window.

This is an independent project. It was tested on Omarchy 4.6.1 with Hyprland. Hardware support and available controls depend on your session. The interface includes English, Danish, and Arabic.

[Install](#install) · [First steps](#first-steps) · [Settings list](#what-you-can-change) · [Shortcuts](#keyboard-shortcuts) · [Update or uninstall](#update-or-uninstall) · [Troubleshooting](#troubleshooting)

## Install

Start in a terminal inside an up-to-date Omarchy session. Use your regular account. Only the package installation command needs administrator privileges.

**1. Install build dependencies** if you don't already have them.

```sh
sudo pacman -S --needed git base-devel cmake qt6-base qt6-declarative qt6-svg qt6-imageformats qt6-wayland python
```

**2. Download and build the app.** The executable is called `omaset`.

```sh
git clone https://github.com/ZaneRamseyGP/omarchy-settings.git
cd omarchy-settings
bin/build
```

**3. Try it before installing.** Opening the window reads your settings. Most changes you make in the window take effect immediately, even when running from the build directory.

```sh
./build/omaset open
```

**4. Install for your account.** Close the test window and run this from the same directory.

```sh
cmake --install build --prefix "$HOME/.local"
```

Press **Super + Space** and search for **Omarchy Settings**, or run `~/.local/bin/omaset open`.

## First steps

Press **/** and type a term like `volume` or `touchpad`. Use the arrow keys to select a result and press **Enter**. An arrow pointing up and right opens a separate tool.

In **Appearance**, select a miniature desktop or press **Ctrl+←** or **Ctrl+→** to preview a theme. Only the Settings window changes while you browse. Choose **Apply theme** to switch the desktop, or press **Esc** to cancel. **View all** opens the full gallery.

In **Windows**, hover over a corner or opacity option or focus it with **Tab**. The three miniature workspaces show the effect over your wallpaper. Click or press **Enter** to apply it. Narrow windows use dropdowns to save space.

[See the workspace layout controls in a light theme](docs/windows.png)

## What you can change

| Section | In this window | Opens an existing tool |
| --- | --- | --- |
| Appearance | Installed themes, monospace font, text size, icon pack | Wallpaper picker |
| Bar & dock | Bar visibility, edges, backgrounds, clock format, dock behavior | Plugins |
| Windows | Layout, gaps, opacity, corners, animations | Hyprland appearance file |
| Notifications | Do not disturb | History and reminders |
| Network | Wi-Fi radio and connection details | Join a network, NetworkManager profiles, DNS, speed test |
| Bluetooth & printers | Bluetooth power, connected devices, printer status | Pairing and print queues |
| Displays | Per-output mode, scaling, rotation, backlight, night light | Monitor panel |
| Sound | Default devices, levels, mute | App mixer and routing |
| Keyboard & mouse | Key repeat, sensitivity, touchpad options and device switches | Layouts, shortcuts, input methods and custom rules |
| Power & battery | Power profile, stay awake, lock and screensaver timing | Power panel |
| Applications | Installed browsers, terminals, editors | Install, remove, other defaults and startup file |
| Privacy & security | Current account and camera tuning availability | Password, lock, authentication, tuned camera |
| Time & language | Current locale, time zone and network time status | Language, formats, time zone and clock |
| Storage | Mounted disk usage | Disks, files and snapshot creation |
| Accessibility | Text size, reduced motion and repeat timing | Dictation and shortcut reference |
| About & updates | OS and hardware details | Rename computer, system monitor, updates and manual |
| More settings | Index of additional categories | Native Omarchy menus |

Search combines the app's categories with labels from the installed stock Omarchy menu. A menu result takes you to the containing submenu. Omarchy applies its own visibility and hardware checks there. Conditional entries may be hidden on your machine. Custom launcher actions and arbitrary configuration keys are outside the index.

Most controls apply immediately. The app asks for confirmation before disruptive actions such as switching radios, changing display modes or disabling an input device. Display changes use Omarchy's persistent commands and have no automatic countdown to revert. The window reads the selected section on entry, on return from another app, after a change and when watched configuration files change. Use **Ctrl+R** for external device changes.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| / or Ctrl+F | Search |
| Ctrl+Up / Ctrl+Down | Previous or next category |
| Ctrl+Left / Ctrl+Right | Preview adjacent themes in Appearance |
| Ctrl+T | Expand or collapse themes in Appearance |
| Ctrl+R | Refresh current section |
| Tab / Shift+Tab | Move focus |
| Arrows, Enter or Space | Navigate and select |
| Escape | Dismiss a dialog, cancel a preview, collapse themes or leave search |
| F1, ? or Ctrl+? | Keyboard reference |
| Q, Ctrl+Q or Ctrl+W | Close the window |

## Update or uninstall

To **update**, close the app and run these commands from the directory you cloned.

```sh
git pull --ff-only
bin/build
cmake --install build --prefix "$HOME/.local"
```

To **uninstall** a local installation made with the commands above, close the app and remove the four installed files. These commands ask before deleting each file. Removing the app leaves your desktop preferences in place.

```sh
rm -i -- "$HOME/.local/bin/omaset" \
  "$HOME/.local/share/applications/omaset.desktop" \
  "$HOME/.local/share/icons/hicolor/scalable/apps/omaset.svg" \
  "$HOME/.local/share/licenses/omaset/LICENSE"
```

## Troubleshooting

- **Missing launcher entry** — Run `~/.local/bin/omaset open` directly. If that works, check that `~/.local/bin` is on your session's `PATH` and sign out and back in.
- **Unavailable setting** — Check that the device is connected and its service is running, then press **Ctrl+R**. Network settings use NetworkManager. Sound settings use a PulseAudio-compatible service such as PipeWire with `pipewire-pulse`.
- **Build error** — Check the dependencies above, then run `bin/build` again. For help, [open an issue](https://github.com/ZaneRamseyGP/omarchy-settings/issues) with your Omarchy version, reproduction steps, and the error message. Remove personal details from logs and screenshots.

## Command line

After installation, use these commands to list sections, read current settings, or open a specific page.

```sh
omaset list --json
omaset show windows --json
omaset open sound
```

To apply a change, use `omaset set PAGE KEY VALUE --json` with an ID and value from the current page. For example, `omaset set windows corners rounded --json` changes the window corners. Use on or off for toggles and integer percentages for sliders. Use the theme card ID with the key `theme`. The CLI requires `--confirm` for disruptive changes and rejects external panel actions. It runs without a display, though session-dependent queries and changes still need their services. The optional `omaset skill install` writes a CLI guide under `~/.agents/skills/omaset`.

## How changes are saved

Commands use argument arrays and a per-page allowlist. The backend delegates to Omarchy wherever possible. Idle timeout edits preserve other JSON values in `~/.config/omarchy/shell.json`. Input controls append or replace their own marked lines in `~/.config/hypr/input.lua`. Both paths use a lock, an atomic save and a sibling `.omaset.bak` file containing the previous version. After an input change the backend reloads Hyprland, checks config errors and verifies the active value. If verification fails, it restores the previous file unless another writer has changed it.

## Development

Run the checks from the repository root.

```sh
/usr/lib/qt6/bin/qmllint --unqualified disable src/*.qml
bin/test
```

Run `bin/catalog` after changing translated strings, then review the other catalogs and rerun `bin/test`. The tests exercise the real QML window with a test backend, temporary input and shell files, simulated Hyprland events and the headless CLI. The live desktop remains untouched.

The [GitHub Actions example](docs/github-actions-test.yml) runs the build and tests in an Arch Linux container. It is inactive in this repository. Maintainers can enable it by placing it at `.github/workflows/test.yml` with a GitHub account authorized to manage workflows.

## License

[MIT](LICENSE). Screenshots show the Tokyo Night and Catppuccin Latte themes included with Omarchy.
