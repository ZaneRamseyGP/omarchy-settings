---
name: omaset
description: Inspect and change Omarchy Settings through its native backend.
---
Run omaset list --json and omaset show PAGE --json to discover current values.
Use omaset set PAGE KEY VALUE --json only for requested changes. Use exact
choice IDs, on/off for toggles and integer percentages for sliders. For a
theme use the card ID with key theme. Confirm disruptive changes with the
user before passing --confirm. Re-read the page to check the result. External
panels and wizards require the graphical app.

Read the glass style with omaset glass --json. Use omaset glass KEY VALUE
for a requested adjustment. Desktop blur changes can reload Hyprland and
require --confirm. The glass style is used by the Liquid motion profile.
