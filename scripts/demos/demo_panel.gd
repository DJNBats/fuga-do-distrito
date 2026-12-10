class_name DemoPanel
extends CanvasLayer
## Painel lateral reutilizável pelas cenas de demonstração: título, texto,
## checkboxes, sliders, botões e listas. Tudo criado em código.

const WIDTH := 340.0
## Largura útil (painel − margens − barra de scroll).
const CONTENT_WIDTH := 290.0

var box: VBoxContainer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -WIDTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # nunca sai do ecrã pela direita
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.1, 0.92)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)


func add_title(text: String) -> Label:
	var label := add_text(text, 20, Color(1.0, 0.85, 0.2))
	return label


func add_text(text: String, font_size: int = 13, color: Color = Color(0.85, 0.85, 0.9)) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(CONTENT_WIDTH, 0)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	box.add_child(label)
	return label


func add_separator() -> void:
	box.add_child(HSeparator.new())


func add_check(text: String, initial: bool, callback: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	check.button_pressed = initial
	check.toggled.connect(callback)
	_fit(check)
	box.add_child(check)
	return check


func add_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	_fit(button)
	box.add_child(button)
	return button


## Impede que textos longos alarguem o painel (o texto é cortado com dica).
func _fit(button: Button) -> void:
	button.clip_text = true
	button.tooltip_text = button.text
	button.custom_minimum_size = Vector2(CONTENT_WIDTH, 0)


func add_option(text: String, items: Array, callback: Callable) -> OptionButton:
	if text != "":
		add_text(text)
	var option := OptionButton.new()
	for item in items:
		option.add_item(str(item))
	option.fit_to_longest_item = false
	option.item_selected.connect(callback)
	_fit(option)
	box.add_child(option)
	return option


## Slider com etiqueta "Nome: valor". O callback recebe o novo valor (float).
func add_slider(text: String, min_value: float, max_value: float, step: float,
		initial: float, callback: Callable) -> HSlider:
	var label := add_text("%s: %s" % [text, _fmt(initial, step)], 12)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = initial
	slider.custom_minimum_size = Vector2(CONTENT_WIDTH, 18)
	slider.value_changed.connect(func(v: float) -> void:
		label.text = "%s: %s" % [text, _fmt(v, step)]
		callback.call(v))
	box.add_child(slider)
	return slider


static func _fmt(value: float, step: float) -> String:
	return str(int(value)) if step >= 1.0 else "%.2f" % value
