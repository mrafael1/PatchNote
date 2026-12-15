extends SceneTree
## M142 (owner 2026-12-15: "change godot loading screen to a personnal one"): draws the boot splash
## (`application/boot_splash/image`) with the game's art kit and saves it to res://boot/splash.png.
## Godot shows the splash before any script runs, so it has to be an image file: this tool is its
## source (art drawn in GDScript, the lint's one exempt image; the drawing is BootScreen.art, frame 0).
## Re-run it after a change to the art:
##   godot --headless --path . -s tools/make_splash.gd
## 320 x 180 art px, shown at the biggest fit (stretch Keep, no filter) on the game's ink; BootScreen,
## the first scene, then draws the same picture in the same place and animates it while the run loads.

const OUT := "res://boot/splash.png"


func _initialize() -> void:
	var b: Object = (load("res://card/boot_screen.gd") as GDScript).call(&"art", 0, 0)   # no class names here: they compile before the autoloads
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err: int = b.img.save_png(OUT)
	print("make_splash: %s %dx%d (%s)" % [OUT, b.w, b.h, error_string(err)])
	quit(0 if err == OK else 1)
