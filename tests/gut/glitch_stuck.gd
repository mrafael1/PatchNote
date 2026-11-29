extends ScriptedEvent
## M64 test fixture (test_glitches): a glitch whose script never fixes anything. It turns gravity
## left, slows time, applies a mutation of its own, holds the clock and waits a minute: the
## EventPlayer's cap must cut it and take all of it back.


func play(ctx: EventContext) -> void:
	ctx.step(1)
	ctx.hold_clock(true)
	ctx.request_edit(&"edit_gravity_left")
	ctx.request_edit(&"edit_slowmo")
	ctx.apply_mutation(&"edit_enemy_speed")
	if not await ctx.wait(60.0):
		return
	ctx.step(2)
