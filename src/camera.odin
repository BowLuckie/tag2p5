package tag2p5

import "core:math/linalg"

update_camera :: proc(lvl: ^Level, dt: f32) {
	gc := &lvl.gc
	players := lvl.players
	if len(players) == 0 do return

	screen_w, screen_h := f32(GAME_WIDTH), f32(GAME_HEIGHT)
	arena_w := f32(lvl.arena.tilemap.width) * f32(lvl.arena.tilemap.tile_width)
	arena_h := f32(lvl.arena.tilemap.height) * f32(lvl.arena.tilemap.tile_height)

	min_x := players[0].center.x
	max_x := players[0].center.x
	min_y := players[0].center.y
	max_y := players[0].center.y

	for i in 1 ..< len(players) {
		p := players[i].center
		min_x = min(min_x, p.x)
		max_x = max(max_x, p.x)
		min_y = min(min_y, p.y)
		max_y = max(max_y, p.y)
	}

	min_x -= CAM_PADDING_X
	max_x += CAM_PADDING_X
	min_y -= CAM_PADDING_Y
	max_y += CAM_PADDING_Y

	bounds_w := max_x - min_x
	bounds_h := max_y - min_y

	zoom_x := screen_w / bounds_w
	zoom_y := screen_h / bounds_h
	gc.zoom = clamp(min(zoom_x, zoom_y), 0, MAX_ZOOM)

	half_view_w := (screen_w / 2) / gc.zoom
	half_view_h := (screen_h / 2) / gc.zoom

	desired := Vector2{min_x + bounds_w / 2, min_y + bounds_h / 2}
	t_pos := clamp(CAM_FOLLOW_SPEED * dt, 0, 1)
	gc.target = linalg.lerp(gc.target, desired, t_pos)

	for player in players {
		if player.center.x - half_view_w > gc.target.x {
			gc.target.x = player.center.x - half_view_w
		}
		if player.center.x + half_view_w < gc.target.x {
			gc.target.x = player.center.x + half_view_w
		}
		if player.center.y - half_view_h > gc.target.y {
			gc.target.y = player.center.y - half_view_h
		}
		if player.center.y + half_view_h < gc.target.y {
			gc.target.y = player.center.y + half_view_h
		}
	}

	if arena_w <= 2 * half_view_w {
		gc.target.x = arena_w / 2
	} else {
		gc.target.x = clamp(gc.target.x, half_view_w, arena_w - half_view_w)
	}

	gc.target.y = min(gc.target.y, arena_h - half_view_h)

	gc.offset = {screen_w / 2, screen_h / 2}
}
