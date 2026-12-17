extends RefCounted

# Performance guards (rendimiento): the adaptive graphics quality, the
# interface that skips restyling unchanged buttons and the catalog previews
# that stop rendering once drawn. Run from smoke.gd, which owns check().

const Quality = preload("res://scripts/quality.gd")
const WallMirror = preload("res://scripts/wall_mirror.gd")
const TEST_PATH = "user://calidad-prueba.cfg"

func run(t, game):
	_check_quality(t)
	var button = game.ui.button(game.ui.root,"Test",Vector2.ZERO,Vector2(60,30),func(): pass)
	var key = button.get_instance_id()
	button.hide()
	var hidden = not game.ui.botones_visibles.has(key)
	button.show()
	var restored = game.ui.botones_visibles.has(key)
	button.free()
	t.check(hidden and restored and not game.ui.botones_visibles.has(key),"Only visible live buttons are measured")
	var hud = load("res://scripts/ui.gd")
	t.check(hud.phone_canvas(Vector2i(390,800))==hud.phone_canvas(Vector2i(1170,2400)),"Phone HUD keeps the same logical size at high density")
	t.check(hud.phone_canvas(Vector2i(844,390)).y<700,"Landscape phone has more room for touch controls")
	_check_restyle(t,game)
	_check_previews(t,game)

func _feed(quality, frame: float, seconds: float) -> bool:
	var stepped = false
	for i in range(ceili(seconds/frame)):
		if quality.update(frame): stepped = true
	return stepped

func _check_quality(t):
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	t.check(Quality.is_slow([0.03,0.03,0.03]) and not Quality.is_slow([0.016,0.016,0.2]) and not Quality.is_slow([0.016,0.03,0.03,0.016,0.016]),"Slowness needs both the average and the median frame to miss 48 fps")
	var quality = Quality.new(null,true,TEST_PATH)
	var start = quality.level
	t.check(not _feed(quality,1.0/60.0,20.0) and quality.level==start,"A smooth game keeps its quality")
	t.check(_feed(quality,1.0/30.0,8.0) and quality.level==start+1 and WallMirror.refresh_rate==float(Quality.LEVELS[start+1].mirror_fps),"A slow game steps down one level and the mirror refreshes less")
	t.check(not _feed(quality,1.0/30.0,2.0),"After a change it waits before judging again")
	t.check(not _feed(quality,0.5,10.0) and quality.level==start+1,"Hidden tabs and loading pauses are not taken as slowness")
	_feed(quality,1.0/20.0,120.0)
	t.check(quality.level==Quality.LEVELS.size()-1,"It never goes below the lightest level")
	var again = Quality.new(null,true,TEST_PATH)
	t.check(again.level==Quality.LEVELS.size()-1,"The level reached is remembered on this device")
	t.check(Quality.density_factor(1.0)==1.0 and is_equal_approx(Quality.density_factor(3.0),0.5) and is_equal_approx(Quality.density_factor(2.0),0.75),"Dense screens draw the 3D at no more than 1.5 pixels per point")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Quality.new(null,false,TEST_PATH).apply()
	t.check(WallMirror.refresh_rate==float(Quality.LEVELS[0].mirror_fps),"The mirror goes back to full rate at high quality")

func _check_restyle(t, game):
	var ui = game.ui
	ui.refresh()
	var style = ui.swatches[0].get_theme_stylebox("normal")
	ui.refresh()
	t.check(ui.swatches[0].get_theme_stylebox("normal")==style,"Refreshing the interface keeps unchanged button styles")
	var before = game.color_index
	game.set_color((before+1)%game.COLORS.size())
	ui.refresh()
	t.check(ui.swatches[0].get_theme_stylebox("normal")!=style,"A changed choice restyles its button")
	game.set_color(before)

func _check_previews(t, game):
	var container = Control.new()
	container.visible = false
	game.ui.root.add_child(container)
	var viewport = SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)
	game.ui._freeze_after_drawn(container,viewport)
	for i in range(6): RenderingServer.frame_post_draw.emit()
	var waited = viewport.render_target_update_mode==SubViewport.UPDATE_WHEN_VISIBLE
	container.visible = true
	for i in range(game.ui.PREVIEW_FRAMES): RenderingServer.frame_post_draw.emit()
	t.check(waited and viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"A catalog preview keeps drawing until it has been shown, then stops")
	container.queue_free()
