extends Control

var time_passed: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = -4096

func _process(delta: float) -> void:
	time_passed += delta * 2.5
	queue_redraw()

func _draw() -> void:
	var screen_size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, screen_size), Color("#0b0e14"))

	var cols := 18
	var rows := 12
	var cell_w := screen_size.x / cols
	var cell_h := screen_size.y / rows

	for row in range(rows + 2):
		for column in range(cols + 2):
			if (row + column) % 2 != 0:
				continue
			var wave_offset_x := sin(time_passed + row * 0.3 + column * 0.2) * 20.0
			var wave_offset_y := cos(time_passed * 0.8 + column * 0.3) * 15.0
			var position := Vector2(column * cell_w + wave_offset_x - 30, row * cell_h + wave_offset_y - 30)
			var alpha := 0.03 + sin(time_passed + column * 0.4) * 0.015
			draw_rect(Rect2(position, Vector2(cell_w * 0.85, cell_h * 0.85)), Color(1, 1, 1, alpha))
