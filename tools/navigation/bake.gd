extends Node
## Bakes the navigation of the level, or checks whether it is up to date.
## tools/bake_navigation.sh starts it:
##   -- [--check] [--level=res://level/dry_ford.tscn] [--folder=res://level/navigation]
## Exit code 0, or 1 if something failed or the baked files are older than the level.

const LEVEL: String = "res://level/dry_ford.tscn"
const FOLDER: String = "res://level/navigation"


func _ready() -> void:
	var level_path: String = LEVEL
	var folder: String = FOLDER
	var only_check: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--check":
			only_check = true
		elif argument.begins_with("--level="):
			level_path = argument.trim_prefix("--level=")
		elif argument.begins_with("--folder="):
			folder = argument.trim_prefix("--folder=")
		else:
			printerr("bake: unknown argument %s" % argument)
			get_tree().quit(1)
			return
	var level: Node3D = (load(level_path) as PackedScene).instantiate() as Node3D
	# The files from before are not needed, and after a change of the level they may not fit it.
	for old: Node in level.find_children("*", "LevelNavigation", true, false):
		(old as LevelNavigation).data = []
	add_child(level)
	var baker: NavigationBaker = NavigationBaker.new(level)
	var ok: bool = await _check(baker, folder) if only_check else await _bake(baker, folder)
	# Stoves and feelers sound from the start, and the engine reports a sound that still plays at
	# the end as an error. The audio thread lets go of it a moment after its player is gone.
	level.free()
	for frame: int in 5:
		OS.delay_msec(20)
		await get_tree().process_frame
	get_tree().quit(0 if ok else 1)


func _bake(baker: NavigationBaker, folder: String) -> bool:
	for state: WaterSystem.State in WaterSystem.State.values():
		var data: NavigationData = await baker.bake(state)
		for line: String in baker.report:
			print("[navigation] ", line)
		var error: Error = ResourceSaver.save(data, path_of(folder, state), ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			printerr("bake: %s cannot be written: %s" % [path_of(folder, state), error_string(error)])
			return false
	return true


func _check(baker: NavigationBaker, folder: String) -> bool:
	var ok: bool = true
	for state: WaterSystem.State in WaterSystem.State.values():
		var path: String = path_of(folder, state)
		var data: NavigationData = load(path) as NavigationData if ResourceLoader.exists(path) else null
		if data == null or not await baker.is_up_to_date(data):
			print("[navigation] %s is older than the level; run tools/bake_navigation.sh" % path)
			ok = false
	if ok:
		print("[navigation] the baked files are up to date")
	return ok


static func path_of(folder: String, state: WaterSystem.State) -> String:
	return folder.path_join(String(WaterSystem.State.keys()[state]).to_lower() + ".res")
