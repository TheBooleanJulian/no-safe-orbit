extends Control
## The first scene: the saved window mode, graphics and volumes are in place
## before the TheBooleanJulian logo plays (its sound follows the master volume).


func _enter_tree() -> void:
	InputBindings.apply_saved()
	DisplaySettings.apply_saved()
	GameSettings.apply(get_tree())
