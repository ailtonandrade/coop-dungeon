extends Label
## Dica de botões que acompanha o aparelho em uso e troca na hora: teclado e mouse, controle
## do Xbox ou do PlayStation (InputService.prompts_changed). `pad` é escrito com os botões do
## Xbox ("A confirma · B volta"); no PlayStation vira ✕ ○ □ △, L1/R1. `keys` vale no teclado.
## Feito por UiSkin.prompt.

var pad := ""
var keys := ""
## Jogador dono da dica (o aparelho dele); -1 = tela toda (último aparelho tocado).
var slot := -1
## Só o controle (coluna "Controle" da tela de controles): segue a família do último controle.
var pad_only := false


func _enter_tree() -> void:
	InputService.prompts_changed.connect(refresh)
	refresh()


func _exit_tree() -> void:
	InputService.prompts_changed.disconnect(refresh)


func set_texts(pad_text: String, keys_text: String) -> void:
	pad = pad_text
	keys = keys_text
	refresh()


func refresh() -> void:
	if pad_only:
		text = InputService.pad_text(Txt.t(pad), InputService.last_pad_family())
	else:
		text = InputService.prompt(Txt.t(pad), Txt.t(keys), slot)
