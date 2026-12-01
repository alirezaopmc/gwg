class_name SlowTimeModifier
extends Modifier
## Increases tick interval by 15% per stack and adds a subtle blue screen tint.

const INTERVAL_MULTIPLIER: float = 1.15
const TINT_COLOR: Color = Color(0.3, 0.5, 1.0, 0.06)
const TINT_NAME: StringName = &"SlowTimeTint"


func _on_setup() -> void:
	hook(Hooks.MODIFY_TICK_INTERVAL, _on_modify_interval)
	_add_tint_visual()
	services.request_interval_refresh()


func on_stacks_changed() -> void:
	services.request_interval_refresh()


func _add_tint_visual() -> void:
	if services.view == null or services.view.screen_fx == null:
		return
	var tint: ColorRect = ColorRect.new()
	tint.name = TINT_NAME
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.color = TINT_COLOR
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_visual(tint, services.view.screen_fx)


func _on_modify_interval(ctx: HookContext) -> void:
	var ictx: IntervalContext = ctx as IntervalContext
	if ictx == null:
		return
	ictx.interval *= pow(INTERVAL_MULTIPLIER, float(stacks))
