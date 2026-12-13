import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class Cli(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.environment = dict(os.environ, HOME=tmp.name, PATH=tmp.name, OMARCHY_PATH=tmp.name)
        for key in ["DISPLAY", "WAYLAND_DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE"]:
            self.environment.pop(key, None)
        script = self.home / "omarchy"
        script.write_text("""#!/bin/sh
case "$*" in
  'theme list --folders') echo midnight ;;
  'font current') echo Mono ;;
  'font list') echo Mono; echo "Mono Two" ;;
  'theme bg set '*|'font set '*) printf '%s\\n' "$@" > "$HOME/calls" ;;
esac
""")
        script.chmod(0o700)

    def call(self, *args, success=True):
        response = subprocess.run([binary, *args, "--json"], env=self.environment,
                                  capture_output=True, timeout=10, text=True)
        self.assertEqual(response.returncode, 0 if success else 1, response.stderr)
        return json.loads(response.stdout if success else response.stderr.strip().splitlines()[-1])

    def test_discovery(self):
        pages = self.call("list")["pages"]
        self.assertEqual(len(pages), len(set(pages)))
        for name in pages:
            self.assertTrue(self.call("show",name)["groups"])
        self.assertEqual(self.call("show","appearance")["appearance"]["cards"][0]["id"],"midnight")

    def test_theme_preview(self):
        theme = self.home / "themes/midnight"
        theme.mkdir(parents=True)
        (theme / "colors.toml").write_text(
            'background = "#eeeeee"\nfg = "#202020"\naccent = "#aabbcc"\ncolor1 = "#ff3344"\n'
        )
        card = self.call("show", "appearance")["appearance"]["cards"][0]
        self.assertEqual(card["colors"], {"background": "#eeeeee", "foreground": "#202020", "accent": "#aabbcc",
                                          "selection": "#eeeeee", "red": "#ff3344"})
        self.assertTrue(card["light"])
        self.assertEqual(card["onAccent"], "#000000")
        self.assertEqual(card["palette"], ["#ff3344"])

    def test_wallpaper(self):
        current = self.home / ".local/state/omarchy/current"
        photos = current / "theme/backgrounds"
        photos.mkdir(parents=True)
        (current / "theme.name").write_text("midnight")
        image = photos / "Blue Moon.png"
        image.touch()
        (photos / "video.mp4").touch()
        (current / "background").symlink_to(image)
        listing = self.call("show", "appearance")["appearance"]
        self.assertEqual(len(listing["backgrounds"]), 1)
        self.assertEqual(listing["activeBackground"], listing["backgrounds"][0]["id"])
        self.call("set","appearance","background","file:///tmp/no.png",success=False)
        self.call("set","appearance","background",listing["activeBackground"])
        self.assertEqual((self.home / "calls").read_text().splitlines(), ["theme","bg","set",str(image)])

    def test_set(self):
        for value in ["Not installed", "Mono; reboot", "--help"]:
            self.call("set","appearance","font",value,success=False)
        self.call("set","appearance","wallpaper","",success=False)
        self.assertFalse((self.home/"calls").exists())
        self.call("set","appearance","font","Mono Two")
        self.assertEqual((self.home/"calls").read_text().splitlines(), ["font","set","Mono Two"])

    def test_confirmation(self):
        path = self.home / ".config/omarchy/shell.json"
        path.parent.mkdir(parents=True)
        path.write_text('{"idle":{"lock":300}}')
        self.call("set","power","lock","600",success=False)
        self.assertEqual(json.loads(path.read_text())["idle"]["lock"],300)
        self.call("set","power","lock","600","--confirm")
        self.assertEqual(json.loads(path.read_text())["idle"]["lock"],600)


if __name__ == "__main__":
    binary = sys.argv.pop(1)
    unittest.main()
