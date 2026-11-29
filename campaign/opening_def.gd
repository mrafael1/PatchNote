class_name OpeningDef
extends Resource
## M60a (PLAN v10 0.10.2, "Opening"): the lines of the opening beats, O1 to O4, before the
## game window exists (the chat and the blob only). Line syntax, the AI's lowercase S0 voice;
## every line is a draft and the owner's to edit. Typed text is answered by ReplyBuckets
## (campaign/replies/replies.tres); these are the beats' own lines. Opening (ui/always_on/)
## plays them; the counters that walk each list live there (no RNG).
##
## Data: campaign/replies/opening.tres (DEFAULT_PATH).

const DEFAULT_PATH := "res://campaign/replies/opening.tres"

## O1 Alone: the blob to itself, one line at a time on a slow loop (wrapping).
@export var alone: PackedStringArray = []
## O3 The ask: the first is the first ask; a no or an unclear answer asks again with the next.
@export var ask: PackedStringArray = []
## O3: a no, each time the next line (wrapping), then the ask again.
@export var no_lines: PackedStringArray = []
## O3: anything that is neither a yes nor a no, then the ask again.
@export var unclear: PackedStringArray = []
## O3 -> O4: the yes lands (before the installer's question, when it is due).
@export var yes_lines: PackedStringArray = []
## M60a: the AI hands over to the installer's first-run question (only when it is due).
@export var installer: PackedStringArray = []
## O4 Joy: the burst; the game window comes in after the last one.
@export var joy: PackedStringArray = []


static func load_default() -> OpeningDef:
	return load(DEFAULT_PATH) as OpeningDef


## Line `n` of `list` (wrapping), parsed; null when the list is empty.
static func line_of(list: PackedStringArray, n: int) -> Line:
	if list.is_empty():
		return null
	return Line.parse(list[posmod(n, list.size())])


## Everything wrong with the data: an empty list, a line that does not parse or has a condition.
func problems() -> Array[String]:
	var out: Array[String] = []
	var lists := {"alone": alone, "ask": ask, "no_lines": no_lines, "unclear": unclear,
			"yes_lines": yes_lines, "installer": installer, "joy": joy}
	for k: String in lists:
		var list: PackedStringArray = lists[k]
		if list.is_empty():
			out.append("opening: '%s' has no lines" % k)
		for src in list:
			var l := Line.parse(src)
			if l.problem != "":
				out.append("opening: %s" % l.problem)
			elif l.when != &"":
				out.append("opening: '%s' has a condition (the opening has none)" % src)
	return out
