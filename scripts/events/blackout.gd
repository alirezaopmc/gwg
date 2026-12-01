class_name BlackoutEvent
extends GameEvent
## Timed event that darkens the screen except for a spotlight around the snake's head.

const SHADER: Shader = preload("res://shaders/blackout.gdshader")

var _overlay: ColorRect = null
var _material: ShaderMaterial = null


func _process(_delta: float) -> void:
	_update_light()


func _on_setup() -> void:
	if services == null or services.view == null or services.view.screen_fx == null:
		return
	_overlay = ColorRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_overlay.material = _material
	add_visual(_overlay, services.view.screen_fx)
	_update_light()


func _update_light() -> void:
	if not is_instance_valid(_overlay) or _material == null:
		return
	if not _overlay.is_inside_tree():
		return
	if services == null or services.world == null:
		return
	if services.world.snake == null or services.world.snake.body.is_empty():
		return
	var rect_size: Vector2 = _overlay.get_viewport_rect().size
	if rect_size.x <= 0.0 or rect_size.y <= 0.0:
		return
	var head_pos: Vector2 = BoardLayout.cell_center(services.world.snake.head())
	_material.set_shader_parameter(&"light_uv", head_pos / rect_size)
	_material.set_shader_parameter(&"viewport_size", rect_size)
