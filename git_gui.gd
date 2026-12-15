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

class CmdReturn:
	var code: int
	var output: Array[String]

func run_cmd(cmd: String, print_output := true) -> CmdReturn:
	var ret := CmdReturn.new()
	ret.code = OS.execute("CMD.exe", ["/C", cmd], ret.output, true, false)
	if print_output: print("\n".join(ret.output).strip_edges())
	return ret


func status() -> void:
	var line0 := run_cmd("git status").output[0]
	line0 = line0.substr(0, line0.find("\n"))
	var branch := line0.substr(line0.rfind(" "))
	print_rich("[color=green]Current branch:%s[/color]" % branch)


func pull() -> bool:
	var error := run_cmd("git pull").code
	if !error:
		status()
		print_rich("[color=green]Pull finished; [b]Remember to refresh files[/b][/color]")
	else:
		print_rich("[color=red]Failed to pull (%s)[/color]" % error)
	return !error


func clear_changes() -> bool:
	var error := run_cmd("git restore .").code
	if !error:
		print_rich("[color=orange]Local changes wiped; [b]Remember to refresh files[/b][/color]")
	else:
		print_rich("[color=red]Failed to wipe (%s)[/color]" % error)
	return !error


func switch_branch(id: StringName) -> void:
	var error := run_cmd("git checkout %s" % id).code
	if !error:
		if pull():
			print_rich("[color=green]Branch switched: %s[/color]" % id)
	else:
		print_rich("[color=red]Failed to checkout; Clear local changes first.[/color]")
