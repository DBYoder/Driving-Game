class_name FarmView
extends CanvasLayer
## Your farm (FarmYard), behind the farm game's screens (layer 5, under the menus): drawn in a
## world of its own, like the sale ring, and only while it's shown. FarmMenus shows it while one
## of the farm game's screens is up, dresses it for your farm's week and frames what the
## screen's line is about.

var yard: FarmYard
var _viewport: SubViewport


func setup() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	var view := SubViewportContainer.new()
	view.stretch = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(view)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(_viewport)
	yard = FarmYard.new()
	_viewport.add_child(yard)
	visible = false
	visibility_changed.connect(_shown)


func _shown() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	if visible and is_inside_tree():
		_viewport.msaa_3d = get_viewport().msaa_3d
		if yard.shadows != Settings.shadows:
			yard.set_shadows(Settings.shadows)
