extends SceneTree
func _initialize() -> void:
	for p in ["res://scripts/game.gd","res://scripts/ui_kit.gd","res://scripts/fx.gd","res://scripts/stadium.gd","res://scripts/street.gd","res://scripts/corner_art.gd","res://scripts/board.gd","res://scripts/dice_view.gd","res://scripts/weather_fx.gd","res://scripts/lobby.gd","res://scripts/main.gd","res://scripts/net/colyseus_client.gd","res://scripts/net/msgpack.gd"]:
		var s = load(p)
		print(p, " -> ", "OK" if s != null and s.can_instantiate() else "FAIL")
	quit()
