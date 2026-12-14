# System tools and command line

[Watch the video](https://zaneramseygp.github.io/omarchy-settings/#06-system) · [All tutorials](README.md)

## 00:00 · Default apps

Let's choose what opens when you click a link. Start in Applications. Your default browser, terminal and editor are grouped together here.

## 00:09 · Switch browsers

Open Web browser. You'll see supported browsers that are already installed. If the one you want isn't here, check the Store first.

## 00:17 · Startup apps

To see what opens when you sign in, scroll down to Startup apps. This is a live configuration file. I'll close it without saving.

## 00:26 · Privacy and security

In Privacy and security, you'll find your account and sign-in options. Camera controls appear here when your hardware supports them.

## 00:35 · Language and region

Want to keep the menus in English, but change how dates look? Leave Desktop language alone and open Regional formats instead.

## 00:44 · Time zone

If the clock is an hour off, check your time zone. Choose your region and city. The system may ask you to authenticate the change.

## 00:52 · Check storage

In Storage, these bars show how much space you're using. You'll also find the option to create a system snapshot here.

## 01:00 · About and updates

Need to check which version you're running? Open About and updates. Scroll down for system maintenance, or open System monitor to see what's running.

## 01:10 · More settings

If you're still looking for a particular tool, try More settings. This takes you into the other Omarchy menus available on your machine.

## 01:18 · Open a page directly

Here's a shortcut for the terminal. The first command lists the page names. Use one of those names with “open” to jump straight to that page.

~~~sh
omaset list --json
omaset open sound
~~~

## 01:28 · Read the current values

To see the controls and their current values, use “show” instead. The second command prints your glass settings. Neither command changes anything.

~~~sh
omaset show sound --json
omaset glass --json
~~~

## 01:37 · Change a single value

Let's adjust the reflections. Make a note of the old value first. I'll set it to sixty-five, then read it back to check that it stuck.

~~~sh
omaset glass reflection 65
omaset glass --json
~~~

## 01:46 · Update Settings

To update the app, close Settings and go back to the project folder. Pull the latest changes, rebuild, and install again. That's it. You're ready to reopen Settings.

~~~sh
cd omarchy-settings
git pull --ff-only
bin/build
cmake --install build --prefix "$HOME/.local"
~~~
