extends NavigationRegion2D
## Malha de navegação da fase: o chão por onde o vigia consegue andar.
## É refeita sozinha toda vez que a fase começa, a partir das colisões do mapa
## (paredes, caixas, barris, sacos). Mudou o mapa? Não precisa fazer nada.
## A área de chão é o retângulo do mapa do grupo "limites_camera" (o mesmo da câmera).
## Quem fica parado no caminho sem fazer parte do mapa (os carvoeiros conversando)
## entra no grupo "obstaculos_navegacao" e também é recortado. Quando um deles
## vai embora, ele pede para refazer a malha: call_group("navegacao", "refazer").
##
## Não precisa apertar o "Bake" do editor neste nó: a malha é feita quando o jogo começa.
## Para ver a malha e o caminho do vigia com o jogo rodando:
## menu Depurar → Navegação Visível.

const GRUPO_OBSTACULOS := "obstaculos_navegacao"

## Folga em volta das paredes e objetos, em pixels. Tem que cobrir o corpo do vigia
## a partir dos pés: ele vai 13 px para cima, então 14 deixa 1 px de sobra.
## Menos que isso, ele raspa a cabeça nas quinas e trava.
@export var folga := 14.0


func _ready() -> void:
	add_to_group("navegacao")
	refazer.call_deferred()  # depois que toda a fase estiver pronta


func refazer() -> void:
	var raiz := owner if owner else get_parent()
	var mapa := get_tree().get_first_node_in_group("limites_camera") as TileMapLayer
	if raiz == null or mapa == null:
		push_warning("Navegação: não achei o mapa (camada no grupo limites_camera).")
		return

	# A malha sai nas coordenadas da raiz da fase; este nó fica alinhado com ela.
	global_transform = (raiz as Node2D).global_transform

	# Chão = o retângulo do mapa. As colisões são recortadas dele.
	var area := mapa.get_used_rect()
	var tile := Vector2(mapa.tile_set.tile_size)
	var inicio := (raiz as Node2D).to_local(mapa.to_global(Vector2(area.position) * tile))
	var fim := (raiz as Node2D).to_local(mapa.to_global(Vector2(area.end) * tile))

	var malha := NavigationPolygon.new()
	malha.agent_radius = folga
	malha.parsed_geometry_type = NavigationPolygon.PARSED_GEOMETRY_STATIC_COLLIDERS
	malha.source_geometry_mode = NavigationPolygon.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	malha.add_outline(PackedVector2Array([
		inicio, Vector2(fim.x, inicio.y), fim, Vector2(inicio.x, fim.y),
	]))

	var geometria := NavigationMeshSourceGeometryData2D.new()
	NavigationServer2D.parse_source_geometry_data(malha, geometria, raiz)
	for obstaculo in get_tree().get_nodes_in_group(GRUPO_OBSTACULOS):
		var contorno := _contorno(obstaculo, raiz as Node2D)
		if not contorno.is_empty():
			geometria.add_obstruction_outline(contorno)
	NavigationServer2D.bake_from_source_geometry_data(malha, geometria)
	navigation_polygon = malha


## Retângulo da colisão do obstáculo, nas coordenadas da fase.
func _contorno(obstaculo: Node, raiz: Node2D) -> PackedVector2Array:
	for filho in obstaculo.get_children():
		var forma := filho as CollisionShape2D
		if forma and not forma.disabled and forma.shape is RectangleShape2D:
			var meio := (forma.shape as RectangleShape2D).size / 2.0
			var contorno := PackedVector2Array()
			for canto in [Vector2(-meio.x, -meio.y), Vector2(meio.x, -meio.y), meio, Vector2(-meio.x, meio.y)]:
				contorno.append(raiz.to_local(forma.to_global(canto)))
			return contorno
	return PackedVector2Array()
