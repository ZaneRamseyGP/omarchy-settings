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
        self.environment = dict(os.environ, HOME=tmp.name, PATH=tmp.name, OMARCHY_PATH=tmp.name,
                                XDG_STATE_HOME=str(self.home / "state"))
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
            groups = self.call("show",name)["groups"]
            self.assertTrue(groups)
            rows = [row for group in groups for row in group["rows"] if row["id"]]
            self.assertEqual(len(rows), len({row["id"] for row in rows}), name)
            if name == "input":
                actions = {row["id"]: row["title"] for row in rows}
                self.assertEqual(actions["inputMethods"], "Input methods")
                self.assertEqual(actions["input"], "Advanced input settings")
        self.assertEqual(self.call("show","appearance")["appearance"]["cards"][0]["id"],"midnight")

    def motion_row(self):
        return next(row for group in self.call("show", "windows")["groups"]
                    for row in group["rows"] if row["id"] == "motionProfile")

    def test_glass(self):
        start = self.call("glass")
        self.assertEqual(start["desktop"], 0)
        for key, value in [("angle",360),("blur",0),("tint",6),("reflection",92)]:
            self.call("glass",key,str(value))
            self.assertEqual(self.call("glass")[key],value)
        saved = self.call("glass")
        for key, value in [("angle",361),("blur",-1),("tint",7),("bad",2),("shine","1.5"),("desktop",1)]:
            self.call("glass",key,str(value),success=False)
        self.assertEqual(self.call("glass"),saved)
        path = self.home / "state/omarchy/control-center/glass.json"
        path.write_text("invalid")
        self.assertEqual(self.call("glass"),start)
        self.call("glass","blur","70",success=False)
        self.assertEqual(path.read_text(),"invalid")

    def test_shared_color(self):
        path = self.home / "state/omarchy/control-center/glass.json"
        path.parent.mkdir(parents=True)
        path.write_text(json.dumps({"tint": 7, "custom": "#00ff00", "future": 15}))
        self.assertEqual(self.call("glass")["dye"], 0x00ff01)
        self.call("glass","dye",str(0x1000000))
        data = json.loads(path.read_text())
        self.assertEqual((data["custom"], data["tint"], data["future"]), ("#ffffff", 7, 15))
        self.call("glass","tint","3")
        self.assertEqual(self.call("glass")["dye"], 0)
        self.call("glass","accent",str(0x1000001),success=False)
        self.call("glass","motif","13",success=False)

    def test_local_motion(self):
        self.assertEqual(self.motion_row()["value"], "liquid")
        for profile in ("drift", "quiet", "original", "liquid"):
            self.call("set", "windows", "motionProfile", profile)
            self.assertEqual(self.motion_row()["value"], profile)
        self.call("set", "windows", "motionProfile", "invalid", success=False)
        self.assertFalse((self.home / "state/omarchy/control-center/motion").exists())

    def test_control_center_motion(self):
        module = self.home / ".config/omarchy/plugins/zaneramseygp.control/motion.lua"
        module.parent.mkdir(parents=True)
        module.touch()
        config = self.home / ".config/hypr/hyprland.lua"
        config.parent.mkdir(parents=True)
        config.write_text('dofile("' + str(module) + '")')
        path = self.home / "state/omarchy/control-center/motion"
        path.parent.mkdir(parents=True)
        path.write_text("drift\n")
        self.assertEqual(self.motion_row()["value"], "drift")
        self.call("set", "windows", "motionProfile", "quiet", success=False)
        self.assertEqual(path.read_text(), "drift\n")
        command = self.home / "hyprctl"
        command.write_text('#!/bin/sh\n[ "$1" = reload ] && echo ok\n')
        command.chmod(0o700)
        self.call("set", "windows", "motionProfile", "quiet", "--confirm")
        self.assertEqual(path.read_text(), "quiet\n")
        command.write_text('#!/bin/sh\necho failed\n')
        self.call("set", "windows", "motionProfile", "liquid", "--confirm", success=False)
        self.assertEqual(path.read_text(), "quiet\n")

    def test_shared_glass(self):
        plugin = self.home / ".config/omarchy/plugins/zaneramseygp.control"
        plugin.mkdir(parents=True)
        for name in ["BarWidget.qml","motion.lua"]:
            (plugin/name).write_text("control-center/glass.json")
        config = self.home / ".config/hypr/hyprland.lua"
        config.parent.mkdir(parents=True)
        config.write_text(str(plugin/"motion.lua"))
        state = self.home / "state/omarchy/control-center"
        state.mkdir(parents=True)
        (state/"motion").write_text("liquid")
        command = self.home / "hyprctl"
        command.write_text('#!/bin/sh\necho "$1" >> "$HOME/actions"\necho ok\n')
        command.chmod(0o700)
        self.call("glass","desktop","1",success=False)
        self.call("glass","desktop","1","--confirm")
        self.call("glass","tint","4")
        self.assertEqual((self.home/"actions").read_text(),"reload\n")
        command.write_text("#!/bin/sh\necho failed\n")
        self.call("glass","blur","92","--confirm",success=False)
        self.assertEqual(self.call("glass")["blur"],70)
        self.assertEqual(self.call("glass")["tint"],4)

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
