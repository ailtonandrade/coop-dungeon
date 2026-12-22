extends SceneTree
## Importa as animações da Mixamo (assets/animations/mixamo/*.fbx|*.glb) para os dois corpos.
## No editor: tools/importar_mixamo_editor.gd (Arquivo > Executar).
## Linha de comando:
##   godot --headless --path coop-dungeon -s tools/importar_mixamo.gd [-- arquivos ou pastas]

const SOURCE_DIR := "res://assets/animations/mixamo"
## Corpo -> biblioteca gerada.
const TARGETS := {
	"res://assets/characters/Adventurer.glb": "res://assets/animations/mixamo_humanoid.res",
	"res://assets/characters/Woman.scn": "res://assets/animations/mixamo_humanoid_f.res",
}


func _initialize() -> void:
	for line: String in run_all(OS.get_cmdline_user_args()):
		print(line)
	quit()


static func run_all(paths: Array = []) -> PackedStringArray:
	var files := _collect(paths if not paths.is_empty() else [SOURCE_DIR])
	var lines := PackedStringArray()
	if files.is_empty():
		lines.append("Nenhum .fbx/.glb em %s (veja o LEIA-ME.txt de lá)." % SOURCE_DIR)
		return lines
	var core_script: GDScript = load("res://tools/mixamo_core.gd")
	for target: String in TARGETS:
		lines.append("== corpo " + target.get_file())
		var core: RefCounted = core_script.new()
		core.build(files, target, TARGETS[target])
		lines.append_array(core.log_lines)
	return lines


static func _collect(paths: Array) -> Array:
	var files: Array = []
	for path: String in paths:
		var absolute := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
		if DirAccess.dir_exists_absolute(absolute):
			for file: String in DirAccess.get_files_at(absolute):
				if file.get_extension().to_lower() in ["fbx", "glb", "gltf"]:
					files.append(absolute.path_join(file))
		elif FileAccess.file_exists(absolute):
			files.append(absolute)
	files.sort()
	return files
