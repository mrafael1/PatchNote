class_name KitTutorial
extends RefCounted
## M117 (mockup v35, the owner's pick A): the tutorial's mini-boss, INSTALLER.EXE, a setup wizard
## window on four stubby legs: a cyan title bar with its red close box, a face in the window and a
## progress bar under it. Its tell is that bar: the boss wears "installer_<step>", the bar filled
## step / STEPS. Frames 0 and 1 walk (the legs take turns), 2 is the tell (red eyes, the mouth
## open, the bar red). Drawn in code into KitBuf: no image file. Presentation only.

const STEPS := 8
const W := 62
const H := 54
const BAR := 46          ## the bar's inside, art px
## Sprite name -> frame count (KitArt.frames).
const FRAMES := {
	"installer_0": 3, "installer_1": 3, "installer_2": 3, "installer_3": 3, "installer_4": 3,
	"installer_5": 3, "installer_6": 3, "installer_7": 3, "installer_8": 3,
}


## The look for a bar `u` (0..1) full.
static func look(u: float) -> String:
	return "installer_%d" % clampi(floori(u * STEPS + 0.001), 0, STEPS)


static func draw(name: String, f: int) -> KitBuf:
	return installer(int(name.trim_prefix("installer_")), f)


static func installer(step: int, f: int) -> KitBuf:
	var b := KitBuf.new(W, H)
	var bn := KitArt.ramp("bone")
	var cy := KitArt.ramp("cyan")
	var gr := KitArt.ramp("grey")
	var ink := KitArt.ink()
	var tell := f == 2
	# The legs: the two pairs take turns (a 1 px lift).
	var xs: Array[int] = [8, 20, 38, 50]
	for i in xs.size():
		var up := 1 if f < 2 and (i % 2) == f else 0
		b.rect(xs[i], 42 - up, 4, 11, ink).rect(xs[i] + 1, 42 - up, 2, 10, gr[2]).rect(xs[i] + 1, 42 - up, 1, 10, gr[3])
	# The window, its title bar and its close box.
	b.rect(1, 2, 60, 42, ink).rect(2, 3, 58, 40, bn[3]).rect(2, 11, 58, 1, bn[4]).rect(2, 42, 58, 1, bn[1]).rect(59, 11, 1, 31, bn[2])
	b.rect(2, 3, 58, 8, cy[1]).rect(2, 3, 58, 1, cy[2]).rect(2, 10, 58, 1, cy[0])
	b.rect(5, 6, 3, 3, bn[4]).rect(10, 6, 16, 1, bn[4]).rect(10, 8, 10, 1, cy[2])
	var x0 := 51
	b.rect(x0, 4, 6, 6, KitArt.c("red", 2)).rect(x0, 4, 6, 1, KitArt.c("red", 3))
	for d in 4:
		b.put(x0 + 1 + d, 5 + d, bn[4]).put(x0 + 4 - d, 5 + d, bn[4])
	# The face: the eyes go red on the tell, the mouth opens.
	var eye := KitArt.c("red", 3) if tell else ink
	for ex: int in [16, 39]:
		b.rect(ex, 17, 7, 6, ink).rect(ex + 1, 18, 5, 4, eye)
		if not tell:
			b.put(ex + 1, 18, bn[4])
	b.rect(23, 27, 16, 2, ink)
	if tell:
		b.rect(24, 29, 14, 2, ink).rect(25, 29, 12, 1, KitArt.c("red", 2))
	# The progress bar: mint while it installs, red on the tell.
	b.rect(7, 33, BAR + 2, 7, ink).rect(8, 34, BAR, 5, gr[1])
	var fill := BAR * clampi(step, 0, STEPS) / STEPS
	if fill > 0:
		b.rect(8, 34, fill, 5, KitArt.c("red", 3) if tell else KitArt.c("mint", 3))
		b.rect(8, 34, fill, 1, KitArt.c("red", 4) if tell else KitArt.c("mint", 4))
		b.rect(8, 38, fill, 1, KitArt.c("red", 2) if tell else KitArt.c("mint", 2))
	return b
