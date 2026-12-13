![Overview in the Tokyo Night theme](docs/overview.png)

# Omarchy Settings

A community-built settings app for [Omarchy](https://omarchy.org/). Find desktop, hardware, and system controls in 19 searchable sections. Preview themes, compare window layouts, and adjust everyday settings in one native Qt Quick window.

This is an independent project. It was tested on Omarchy 4.6.1 with Hyprland. Hardware support and available controls depend on your session. The interface includes English, Danish, and Arabic.

[Install](#install) · [First steps](#first-steps) · [Glass style](#glass-style) · [Store](#store) · [Settings list](#what-you-can-change) · [Shortcuts](#keyboard-shortcuts) · [Update or uninstall](#update-or-uninstall) · [Troubleshooting](#troubleshooting)

## Install

Start in a terminal inside an up-to-date Omarchy session. Use your regular account. Only the package installation command needs administrator privileges.

**1. Install build dependencies** if you don't already have them.

```sh
sudo pacman -S --needed git curl xdg-terminal-exec base-devel cmake qt6-base qt6-declarative qt6-shadertools qt6-svg qt6-imageformats qt6-wayland python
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

**Overview** follows the Control Center layout. Click a circle to toggle Wi-Fi, Bluetooth, Focus (Do Not Disturb) or the microphone. Click its label to open the full settings page. When a device is unavailable, the label still works.

Drag **Display** or **Sound** to adjust brightness or volume. Click the speaker to mute or unmute. Scrolling over a slider moves the page and leaves the level alone. The shortcuts below open keyboard shortcuts, the default terminal setting, power controls and motion settings.

Press **/** and type a term like `volume` or `touchpad`. Use the arrow keys to select a result and press **Enter**. An arrow pointing up and right opens a separate tool.

In **Appearance**, select a miniature desktop or press **Ctrl+←** or **Ctrl+→** to preview a theme. Only the Settings window changes while you browse. Choose **Apply theme** to switch the desktop, or press **Esc** to cancel. **View all** opens the searchable gallery. Filter by dark, light or custom themes. Switch to **Wallpapers** to preview still images for the active theme. Use **Manage** for the native video picker, personal wallpaper folder, theme updates and removal. Installing from a URL through Omarchy’s native installer also applies the theme.

In **Windows**, hover over a corner or opacity option or focus it with **Tab**. The three miniature workspaces show the effect over your wallpaper. Click or press **Enter** to apply it. Narrow windows use dropdowns to save space.

Choose **Overview → Motion** or **Windows → Motion** to switch profiles. **Liquid** adds glass panels, responsive toggles and refracting sliders. **Drift** slides pages into place. **Quiet** uses short fades. **Original** restores your existing desktop transitions and turns off the extra effects in Settings. **Accessibility → Reduce motion** takes priority over all four profiles.

When the Control Center motion layer is installed, both apps share one profile. Settings asks before reloading Hyprland. Liquid can enable two-pass blur across the desktop. Without the layer, profiles affect only Settings. Glass samples the wallpaper and never captures other windows. Software rendering uses static highlights.

[Motion profiles with Control Center](docs/motion.png) · [Appearance gallery](docs/appearance.png) · [Workspace layouts in a light theme](docs/windows.png)

## Glass style

Press **Ctrl+G** or open **Appearance → Glass style**. You can also reach the editor from **Windows → Motion**. Choose **Clear**, **Liquid**, **Frosted** or **Prism**. Drag the sample over your wallpaper or focus it with Tab and move it with the arrow keys. Changes stay in the preview until you choose **Apply**. **Esc** cancels the preview. **Reset** followed by **Apply** restores the default style and turns off desktop blur matching.

![Glass editor with a live wallpaper preview](docs/glass.png)

- **Background blur** softens wallpaper detail. **Transparency** controls how much shows through.
- **Reflections** sets how much wallpaper color the edges pick up. **Refraction** bends the image along the rim.
- **Highlights** and **Light angle** position the shine. **Roundness**, **Saturation** and **Tint** change the shape and color.

The style follows the **Liquid** motion profile. Other profiles keep their own appearance. Settings uses a still wallpaper for reflections. Software rendering supports fewer effects.

### Optional Control Center and Glass Bar integration

Settings works on its own. For an existing ZaneRamseyGP Control Center with its motion layer, the connector also links installed Glass Bar pop-ups. It changes only the user plugins, backs up the affected files and leaves the bar layout intact. It requires Python, patch, luac and Qt 6 ShaderTools. Run these commands from the source checkout.

```sh
bin/connect-glass --check
bin/connect-glass
hyprctl reload
hyprctl configerrors
```

The connector checks the supported shader and patch context before installation. Keep the printed backup path. To undo the integration, run `bin/connect-glass --restore BACKUP_PATH`, then reload Hyprland. The restore stops if a plugin has been edited since installation. After a plugin update or rebuilding Glass Bar, run the check again before reconnecting.

**Match desktop blur** is optional. In Liquid mode, enabling it or changing the matched blur reloads Hyprland on Apply. A zero value disables compositor blur. Higher values use up to three blur passes. This affects surfaces that support compositor blur. Third-party applications still draw their own controls. Reduced motion and software rendering can prevent the desktop effect.

Inspect the saved values with `omaset glass --json`. For example, `omaset glass reflection 65` changes rim reflections. Most values range from 0 to 100, angle from 0 to 360 degrees, tint from 0 to 6 and desktop from 0 to 1. Desktop blur changes require `--confirm`. Preferences live in `$XDG_STATE_HOME/omarchy/control-center/glass.json`, normally under `~/.local/state`.

## Store

Choose **Store** at the bottom of the sidebar or run `omaset open store`. The Store fills the window with its own navigation. **Settings** returns to the section you left.

Start on **Discover** for app collections, categories, shell plugins, installed apps and the theme gallery. Choose **Apps**, **Plugins** or **Themes** to search that section. Select a listing to read its description and see its source, available actions and related items. Click a screenshot to enlarge it. Use **Back** to return to the list with your search and position intact. Press **Ctrl+R** to refresh the current list.

![Discover in the Store](docs/store.png)

[App page](docs/app.png) · [Built-in plugin page](docs/plugin.png)

- **Apps** shows a selection of 46 desktop apps when available in your local pacman databases. Filter by category, repository or installation status. The Omarchy and Arch Linux labels identify the package source. Packages can come from other publishers. **Open** starts an installed app when Settings can match it to a supported system launcher. **Install** and **Remove** open an interactive pacman transaction in your terminal. Check the dependency changes before confirming. Use **About & updates** for system updates.
- **Plugins** opens with built-in plugins from the local Omarchy installation. **Installed** also shows local plugins. Use **Manage** to configure plugins through Omarchy. User plugins with their own manifest folder have **Update** and **Remove** actions with terminal confirmation.
- **Verified snapshot** and **Unverified** browse community listings from the [Omarchy plugin directory](https://plugins.omarchy.org/). Only directly installable GitHub repositories with a passing upstream check are included. A verified snapshot means the directory’s verified revision matched its last observed and listed commit. Review the linked snapshot and current source. **Omarchy fetches the latest code, which may differ. Plugins can run with your account’s permissions.** Confirm the download and decide whether to enable it in Omarchy’s terminal prompts.
- **Themes** loads the [community theme gallery](https://omarchy.org/themes/). You can also reach it from **Appearance → Get themes**. The swatches are sampled from the preview image. Review the repository and choose **Add theme**. Settings checks out a new theme under `~/.config/omarchy/themes`, skips existing names and rejects missing `colors.toml` files and symbolic links. Stay in the gallery to go straight to the local preview. Only **Apply theme** changes the desktop.

Opening a community section fetches its directory and visible thumbnails. The directory cache lasts an hour and can be used offline if a refresh fails. Thumbnails need a connection. Settings ignores commands embedded in remote listings. Source labels and snapshot checks cannot guarantee the safety of third-party software.

## What you can change

| Section | In this window | Opens an existing tool |
| --- | --- | --- |
| Overview | Wi-Fi, Bluetooth, Focus, microphone, brightness, sound and shortcuts | — |
| Appearance | Theme and wallpaper previews, monospace font, text size, icon pack | Native theme and background tools |
| Bar & dock | Bar visibility, edges, backgrounds, clock format, dock behavior | Plugins |
| Windows | Layout, gaps, opacity, corners, motion profiles, animations | Hyprland appearance file |
| Notifications | Do not disturb | History and reminders |
| Network | Wi-Fi radio and connection details | Join a network, NetworkManager profiles, DNS, speed test |
| Bluetooth & printers | Bluetooth power, connected devices, printer status | Pairing and print queues |
| Displays | Per-output mode, scaling, rotation, backlight, night light | Monitor panel |
| Sound | Default devices, levels, mute | App mixer and routing |
| Keyboard & mouse | Key repeat, sensitivity, touchpad options and device switches | Layouts, shortcuts, input methods and custom rules |
| Power & battery | Power profile, stay awake, lock and screensaver timing | Power panel |
| Store | Apps, plugins and community theme galleries | Package transactions and plugin management |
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
| Ctrl+Left / Ctrl+Right | Preview adjacent themes or wallpapers |
| Ctrl+B / Ctrl+M | Switch to wallpapers or manage appearance |
| Ctrl+0 | Return to Discover in Store |
| Alt+Left / Escape | Go back in Store |
| Page Up / Page Down | Scroll a Store page |
| Ctrl+1 / Ctrl+2 / Ctrl+3 | Browse apps, built-in plugins or themes in Store |
| Ctrl+4 | Browse community plugins with verified snapshots in Store |
| Ctrl+L / Ctrl+I | Focus Store search or open listing details |
| Ctrl+G | Open the glass editor |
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
omaset open store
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
