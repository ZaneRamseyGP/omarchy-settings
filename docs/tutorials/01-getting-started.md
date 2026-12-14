# Setup and quick controls

[Watch the video](https://github.com/ZaneRamseyGP/omarchy-settings/raw/refs/heads/main/docs/tutorials/01-getting-started.mp4) · [All tutorials](README.md)

Commands assume the directory where you want to clone the repository. Only the dependency installation requires administrator privileges.

## 00:00 · Build dependencies

Start in an up-to-date Omarchy terminal. Copy the dependency command from the README and review the package list.

```sh
sudo pacman -S --needed git curl libvterm lua base-devel cmake \
    qt6-base qt6-declarative qt6-shadertools qt6-svg \
    qt6-imageformats qt6-wayland python
```

## 00:07 · Download and build

Clone the project, enter its folder, and run the build script as your regular user.

```sh
git clone https://github.com/ZaneRamseyGP/omarchy-settings.git
cd omarchy-settings
bin/build
```

## 00:13 · Try it locally

Run the new binary before installing. This is the real app, so changing a setting here can affect your desktop.

```sh
./build/omaset open
```

## 00:20 · Install for your account

Close the test window. Install to your local folder, then press Super and Space to find Omarchy Settings.

```sh
cmake --install build --prefix "$HOME/.local"
```

## 00:28 · Quick controls

On Overview, the round icon toggles a control. The label beside it opens that control’s full settings.

## 00:35 · Focus mode

Click the moon to silence notifications. The status below Focus changes to On. Click again when you want alerts back.

## 00:43 · Brightness and sound

Drag Display to set brightness. Sound works the same way, and the speaker icon toggles mute.

## 00:50 · Connection warnings

Switching off Wi-Fi could disconnect you. Read the warning, then press Escape to leave the connection alone.

## 00:56 · Ctrl + F

Press Control F to browse all settings. Start typing to narrow the list, even if you don’t know the section name.

## 01:04 · Search by task

Try the word natural to find touchpad scrolling. Use the arrow keys to choose the matching result.

## 01:10 · Enter

Press Enter to jump to the setting. Check its current state before deciding whether to switch it.

## 01:16 · Ctrl + R

After connecting hardware, refresh with Control R. Available controls depend on the devices your system detects.

## 01:24 · F1

Press F1 for shortcuts. Escape closes this reference. You can move between sections with Control and the up or down arrow.
