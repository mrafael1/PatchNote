extends ScriptedEvent
## glitch_inverted (PLAN v10 0.10.2 "Glitches", M64): S6's inversion with its slow motion as an
## accident between beats. The AI is thinking, the controls flip and time slows with them (both
## land on the same tick, with no warning: nobody meant it); the flip's arrows show which key goes
## where; then it puts both back. The same two rule edits, nothing left behind.
## Its waits are the EventPlayer's ticks (the seconds the player lives through, whatever the time
## scale): LEAD + FLIP_FOR is under EventPlayer.GLITCH_SECONDS (the player cuts it there).

const EDITS: Array[StringName] = [&"edit_inverted", &"edit_slowmo"]
const LEAD := 1.2        ## the AI thinks aloud, then it slips
const BEAT := 0.6        ## the flip is felt before the AI says what it sees
const FLIP_FOR := 8.0
const NOTICE := 3.0      ## its second line, into the flip


func play(ctx: EventContext) -> void:
	ctx.step(1)
	ctx.hold_clock(true)
	ctx.say(&"thinking")
	if not await ctx.wait(LEAD):
		return
	ctx.step(2)
	if not ctx.request_edit(&"edit_inverted"):
		return   # the flip is already live: nothing happens
	ctx.request_edit(&"edit_slowmo")
	ctx.expression(&"surprised")
	ctx.glitch(0.6, 0.5)
	if not await ctx.wait(BEAT):
		return
	ctx.say(&"slow", true)
	if not await ctx.wait(NOTICE - BEAT):
		return
	ctx.step(3)
	ctx.say(&"backwards")
	if not await ctx.wait(FLIP_FOR - NOTICE):
		return
	ctx.step(4)
	for id in EDITS:
		ctx.remove_edit(id)
	ctx.say(&"fixed", true)   # at once: the fix is seen and said together
	ctx.hold_clock(false)
