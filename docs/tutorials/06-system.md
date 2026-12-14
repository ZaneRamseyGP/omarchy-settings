# System tools and command line

[Watch the video](https://github.com/ZaneRamseyGP/omarchy-settings/raw/refs/heads/main/docs/tutorials/06-system.mp4) · [All tutorials](README.md)

## 00:00 · Default apps

In Applications, choose the browser, terminal and text editor you want to use by default.

## 00:06 · Switch browser

Choose from supported browsers already installed. If your preferred app is missing, check the Store first.

## 00:13 · Startup apps

Open Startup apps to inspect the commands that run when you sign in. Save only changes you understand.

## 00:20 · Privacy and security

Use Privacy and security for account controls, lock options and camera settings. The available controls depend on your hardware.

## 00:29 · Language and region

Desktop language changes the interface. Regional formats control dates, numbers and units. You can adjust these independently.

## 00:38 · Time zones

Choose Time zone for the system clock. A system authentication prompt may appear when you make a change.

## 00:45 · Storage

Review disk usage in Storage. Select Create a system snapshot to read the prompt before making a snapshot.

## 00:52 · About and updates

About and updates shows your system details. Use System monitor to check activity, or System updates for maintenance.

## 01:00 · More settings

More settings lists additional Omarchy menus. Some actions open a native tool and depend on installed features.

## 01:07 · Direct launch

From a terminal, list page identifiers, then open a section directly. This example takes you straight to Sound.

```sh
omaset list --json
omaset open sound
```

## 01:15 · Inspect settings

Use show to read a page’s controls, values and choices. The glass command prints your saved glass recipe.

```sh
omaset show sound --json
omaset glass --json
```

## 01:23 · Change one value

Record the original value first. Set reflection to sixty-five, then read the recipe again to check the result.

```sh
omaset glass reflection 65
omaset glass --json
```

## 01:31 · Update the build

Close Settings and start in the parent of the cloned folder. Pull the latest changes, rebuild and reinstall. Reopen the app to use the new version.

```sh
cd omarchy-settings
git pull --ff-only
bin/build
cmake --install build --prefix "$HOME/.local"
```
