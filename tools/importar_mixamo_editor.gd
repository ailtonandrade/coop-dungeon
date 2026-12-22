@tool
extends EditorScript
## Importa as animações da Mixamo de assets/animations/mixamo/ para os personagens.
## Abra este arquivo no editor de script e use Arquivo > Executar (Ctrl+Shift+X).
## Leia assets/animations/mixamo/LEIA-ME.txt.


func _run() -> void:
	var importer: GDScript = load("res://tools/importar_mixamo.gd")
	for line: String in importer.run_all():
		print(line)
	# Atualiza o sistema de arquivos para o editor ver as bibliotecas novas.
	EditorInterface.get_resource_filesystem().scan()
