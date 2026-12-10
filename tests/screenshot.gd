extends Node
## Ferramenta: abre uma cena, espera N frames e guarda uma captura PNG.
## Útil para imagens do relatório/apresentação.
##
##   godot --path . res://tests/screenshot.tscn -- <cena.tscn> <saida.png> [frames]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Uso: -- <cena.tscn> <saida.png> [frames]")
		get_tree().quit(1)
		return
	var frames := int(args[2]) if args.size() > 2 else 90
	var scene: Node = load(args[0]).instantiate()
	add_child(scene)
	DebugSettings.show_steering = true
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(args[1])
	print("Captura guardada: ", args[1])
	get_tree().quit()
