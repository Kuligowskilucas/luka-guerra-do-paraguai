extends PointLight2D
## Luz de chama (lanterna da parede, lampião do vigia): tremula de leve.
## Só estética: a sombra não esconde o Luka (decisão de 19/11). O raio é o
## texture_scale (1 = 64 px); a força é a energy.

## Quanto a força varia (0 = luz parada).
@export_range(0.0, 0.5) var tremor := 0.08
## Rapidez do tremor.
@export var velocidade_tremor := 6.0

var _base := 1.0
var _t := 0.0


func _ready() -> void:
	_base = energy
	_t = randf() * 100.0  # cada chama tremula num tempo diferente


func _process(delta: float) -> void:
	_t += delta * velocidade_tremor
	energy = _base * (1.0 + tremor * (sin(_t) * 0.6 + sin(_t * 2.3 + 1.7) * 0.4))
