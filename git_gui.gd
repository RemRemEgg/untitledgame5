@tool
class_name GitGui
extends EditorScript

var popup: PopupMenu
var panel: PopupPanel
static var no_deref: EditorScript

enum {
	STATUS,
	PULL,
	CLEAR_CHANGES,
	BRANCH_DEV,
	BRANCH_LVLB,
	MAX_OPIONS
}

const OPTION_NAMES: Array[StringName] = [
	&"Status",
	&"Pull",
	&"Clear Local Changes (!)",
	&"Branch [dev]",
	&"Branch [levelbody]",
]


func _run() -> void:
	print("opening gitgui")
	no_deref = self
	
	popup = PopupMenu.new()
	for i in MAX_OPIONS:
		popup.add_item(OPTION_NAMES[i], i)
	popup.id_pressed.connect(_on_item_pressed)
	popup.close_requested.connect(remove_popup)
	EditorInterface.get_base_control().add_child(popup)
	popup.popup_centered()


func remove_popup() -> void:
	print("closed gitgui")
	Util.remove_and_free(popup)


func _on_item_pressed(id: int) -> void:
	remove_popup()
	print("gitgui: running %s" % OPTION_NAMES[id])
	var thread := Thread.new()
	match id:
		STATUS: thread.start(status, Thread.PRIORITY_HIGH)
		PULL: thread.start(pull, Thread.PRIORITY_HIGH)
		CLEAR_CHANGES: thread.start(clear_changes, Thread.PRIORITY_HIGH)
		BRANCH_DEV: thread.start(switch_branch.bind(&"dev"), Thread.PRIORITY_HIGH)
		BRANCH_LVLB: thread.start(switch_branch.bind(&"levelbody"), Thread.PRIORITY_HIGH)
	
	while thread.is_alive():
		await EditorInterface.get_base_control().get_tree().create_timer(0.1).timeout
	thread.wait_to_finish()


func run_cmd(...args: Array) -> void:
	var output: Array
	for arg:Variant in args:
		OS.execute("CMD.exe", ["/C", arg], output, true, false)
		print("".join(output))


func status() -> void:
	run_cmd("git status")


func pull() -> void:
	run_cmd("git pull")
	status()


func clear_changes() -> void:
	run_cmd("git restore .")
	print_rich("[color=red]Local changes wiped[/color]")


func switch_branch(id: StringName) -> void:
	run_cmd("git checkout %s" % id)
	run_cmd("git pull")
	print_rich("[color=green]Current branch:[/color]")
	run_cmd("git branch --show-current")
