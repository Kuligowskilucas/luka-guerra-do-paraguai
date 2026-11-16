extends Camera2D

func _ready() -> void:
	var mapa := get_tree().get_first_node_in_group("limites_camera") as TileMapLayer
	if mapa == null:
		return
	var area: Rect2i = mapa.get_used_rect()
	var tile: Vector2i = mapa.tile_set.tile_size
	var origem: Vector2 = mapa.global_position
	limit_left = int(origem.x) + area.position.x * tile.x
	limit_top = int(origem.y) + area.position.y * tile.y
	limit_right = int(origem.x) + area.end.x * tile.x
	limit_bottom = int(origem.y) + area.end.y * tile.y
