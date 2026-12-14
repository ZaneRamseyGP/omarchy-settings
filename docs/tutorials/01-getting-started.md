# Setup and quick controls

[Watch the video](https://zaneramseygp.github.io/omarchy-settings/#01-getting-started) · [All tutorials](README.md)

## 00:00 · Before you start

Let's get Omarchy Settings running. Open a terminal and copy this first command from the transcript. It installs the tools we'll need to build the app.

~~~sh
sudo pacman -S --needed git curl libvterm lua base-devel cmake \
    qt6-base qt6-declarative qt6-shadertools qt6-svg \
    qt6-imageformats qt6-wayland python
~~~

## 00:10 · Build Settings

Now grab the project from GitHub. Once it's downloaded, go into the new folder and run the build script. This part can take a minute.

~~~sh
git clone https://github.com/ZaneRamseyGP/omarchy-settings.git
cd omarchy-settings
bin/build
~~~

## 00:19 · Test the build

Let's try it out before we install it. This command opens the full app, so any settings you change here can already affect your desktop.

~~~sh
./build/omaset open
~~~

## 00:28 · Install and launch

Looks good? Close that window and run the install command. Now press Super and Space together, and search for Omarchy Settings.

~~~sh
cmake --install build --prefix "$HOME/.local"
~~~

## 00:37 · Two ways to click

Here's a shortcut that's easy to miss. See the little moon next to Focus? The icon and the label do two different things.

## 00:45 · Silence notifications

I'll click the moon. See how it lights up? Notifications are quiet now. If I click the word Focus instead, I can get to the rest of the notification settings.

## 00:55 · Set the brightness

Let's bring the brightness down a little. Drag the Display slider to the left. Sound works the same way, and the speaker icon is your mute button.

## 01:05 · Keep your connection

What if I hit the Wi-Fi icon by mistake? I get a warning first. I'll press Escape so we stay connected.

## 01:13 · Find a setting

Now, say you want to change the way your touchpad scrolls, but you're not sure where to look. Press Control F.

## 01:20 · Search by name

Just type “natural”. There's Natural scrolling, right at the top. The line underneath tells us where it lives.

## 01:27 · Jump to the control

Hit Enter, and we're right there. Notice the switch is still on. Search takes you to the control without changing it.

## 01:34 · Refresh devices

If you've just plugged something in and it hasn't shown up yet, try Control R to refresh the page.

## 01:41 · Keyboard shortcuts

One last shortcut. Press F1 whenever you need this list. You can use Control and the up or down arrow to move between sections.
