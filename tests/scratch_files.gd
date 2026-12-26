class_name ScratchFiles
extends RefCounted
## Where the tests write: a folder below the one of the system for temporary files, and never
## user://, which belongs to the player. A test that is interrupted leaves its files behind, and there
## they are in nobody's way.


## The path of a file or folder that belongs to this process alone, because the test files run side by
## side. The folder that it lies in is there.
static func path_of(name: String) -> String:
	var folder: String = OS.get_temp_dir().path_join("poltva_tests")
	DirAccess.make_dir_recursive_absolute(folder)
	return folder.path_join("%d_%s" % [OS.get_process_id(), name])
