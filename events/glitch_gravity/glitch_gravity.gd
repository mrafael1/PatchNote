extends ScriptedEvent
## glitch_gravity (PLAN v10 0.10.2 "Glitches", M64): the gravity steps of S5's wrong_variable as an
## accident between beats. The AI is thinking about the levels and gravity goes left, down, up; it
## notices, panics, and puts it back. The same three rule edits, shorter steps, nothing left behind:
## no speed bump, no heal. The chapter's script clock is held, so the script picks up where it was.
## Up comes last, so the player is left at the top, clear of the cards that open at the bottom.
## LEAD + LEFT_FOR + DOWN_FOR + UP_FOR is under EventPlayer.GLITCH_SECONDS (the player cuts it there).

const GRAVITY: Array[StringName] = [&"edit_gravity_left", &"edit_gravity_up", &"edit_gravity_down"]
const LEAD := 1.2        ## the AI thinks aloud, then it slips
const BEAT := 0.8        ## the slide is seen before the AI says what it sees
const LEFT_FOR := 4.6
const UP_FOR := 4.0
const DOWN_FOR := 4.0


func play(ctx: EventContext) -> void:
	ctx.step(1)
	ctx.hold_clock(true)
	ctx.say(&"thinking")
	if not await ctx.wait(LEAD):
		return
	ctx.step(2)
	if not ctx.request_edit(&"edit_gravity_left"):
		return   # a gravity edit is already live: nothing happens
	ctx.expression(&"surprised")
	ctx.glitch(0.6, 0.5)
	if not await ctx.wait(BEAT):
		return
	ctx.say(&"not_that", true)
	if not await ctx.wait(LEFT_FOR - BEAT):
		return
	ctx.step(3)
	ctx.say(&"wrong_one")
	ctx.swap_edit(&"edit_gravity_left", &"edit_gravity_down")
	ctx.glitch(0.4)
	if not await ctx.wait(DOWN_FOR):
		return
	ctx.step(4)
	ctx.say(&"nope")
	ctx.swap_edit(&"edit_gravity_down", &"edit_gravity_up")
	ctx.glitch(0.4)
	if not await ctx.wait(UP_FOR):
		return
	ctx.step(5)
	for id in GRAVITY:
		ctx.remove_edit(id)   # nothing for those not live
	ctx.say(&"fixed", true)   # at once: the fix is seen and said together
	ctx.hold_clock(false)
