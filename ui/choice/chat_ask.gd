class_name ChatAsk
extends Node
## M64.3 (PLAN v10.1 0.11.3, "Chat propositions"): an ask's options as buttons in the chat, not a
## card row: the AI's question is a chat line (FlowAsks says it), the options are the terminal's
## choices (TerminalPanel.ask), drawn by the cabinet's chat as wide buttons or, for a pass's one
## CONFIRM, as one large gold key (TerminalPanel.ask_style). A click on a button, on its row, or
## its number key (choose_1.., by physical key) confirms it; `confirmed` is the ask's answer
## (Main hands it to FlowAsks, which applies it on its next sim tick). The player roams the whole
## time: nothing here holds the game.
##
## Presentation only: it never answers by itself, reads no RNG and never touches the sim. A host
## with no terminal (tools, tests) shows nothing; tools answer the ask at their fixed tick.

signal confirmed(index: int)

var terminal: TerminalPanel
var labels: Array[String] = []
var style: StringName = &""
var _open := false
## The buttons wait while this is true (the AI still has lines to say: each one is a chat line,
## and a new line closes the terminal's open `you>` row). Keys and press() work at once.
var _wait := Callable()
var _shown := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	_unhook()


func is_open() -> bool:
	return _open


## The buttons are up in a real chat (a live host's terminal), not just open for keys and tests.
func on_screen() -> bool:
	return _open and _shown and terminal != null and is_instance_valid(terminal)


## Shows `p_labels` as the chat's propositions: `confirm` draws one large CONFIRM, else wide
## buttons. No terminal: nothing shows, but the ask is open for keys and tests. `wait`: the
## buttons show once it returns false.
func open(p_labels: Array[String], confirm := false, wait := Callable()) -> void:
	close()
	labels = p_labels.duplicate()
	style = &"confirm" if confirm else &"buttons"
	_open = true
	_wait = wait
	_show()


func _show() -> void:
	if not _open or _shown or _waiting():
		return
	_shown = true
	if terminal != null and is_instance_valid(terminal):
		terminal.ask_style = style
		terminal.ask(labels)
		if not terminal.chosen.is_connected(_on_chosen):
			terminal.chosen.connect(_on_chosen)


func _waiting() -> bool:
	return _wait.is_valid() and bool(_wait.call())


func _process(_delta: float) -> void:
	if not _open:
		return
	if not _shown:
		_show()
	elif terminal != null and is_instance_valid(terminal) and terminal._you == null \
			and not terminal.is_busy() and not _waiting():
		# a later chat line closed the buttons (a new line closes the open `you>` row): again
		terminal.ask_style = style
		terminal.ask(labels)


## The ask closed (answered, or the chapter went): the chat's row reads the answer, the buttons go.
func close(answer := -1) -> void:
	if not _open:
		return
	_open = false
	_wait = Callable()
	var shown := _shown
	_shown = false
	_unhook()
	if shown and terminal != null and is_instance_valid(terminal):
		terminal.answer(str(answer + 1) if answer >= 0 and answer < labels.size() else "")
	labels = []


func _unhook() -> void:
	if terminal != null and is_instance_valid(terminal) and terminal.chosen.is_connected(_on_chosen):
		terminal.chosen.disconnect(_on_chosen)


## Button `i` pressed (a click, its number): the answer.
func press(i: int) -> bool:
	if not _open or i < 0 or i >= labels.size():
		return false
	confirmed.emit(i)
	return true


func _on_chosen(i: int) -> void:
	press(i)


func _input(event: InputEvent) -> void:
	if not _open or event.is_echo() or not event.is_pressed():
		return
	for i in labels.size():
		if event.is_action_pressed(StringName("choose_%d" % (i + 1))):
			if press(i):
				get_viewport().set_input_as_handled()
			return
