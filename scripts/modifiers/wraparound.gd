class_name WraparoundModifier
extends Modifier
## Wraps snake movement across opposite board edges and draws a glowing border.

const BORDER_WIDTH: float = 3.0
const BORDER_COLOR: Color = Color(0.35, 0.90, 0.55, 0.75)
const BORDER_NAME: StringName = &"WraparoundBorder"


func _on_setup() -> void:
	hook(Hooks.RESOLVE_MOVE, _on_resolve_move)
	_add_border_visual()


func _add_border_visual() -> void:
	if services.view == null or services.view.board_overlay == null:
		return
	if services.world == null:
		return
	var rect: Rect2 = BoardLayout.board_rect(services.world.board.size)
	var border: Line2D = Line2D.new()
	border.name = BORDER_NAME
	border.closed = true
	border.width = BORDER_WIDTH
	border.default_color = BORDER_COLOR
	border.points = PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	add_visual(border, services.view.board_overlay)


func _on_resolve_move(ctx: HookContext) -> void:
	var mctx: MoveContext = ctx as MoveContext
	if mctx == null:
		return
	var sz: Vector2i = services.world.board.size
	mctx.to = Vector2i(posmod(mctx.to.x, sz.x), posmod(mctx.to.y, sz.y))
