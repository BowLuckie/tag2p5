package tag2p5

import "core:math"
import "ext:renderer"
import rl "vendor:raylib"

render_game :: proc(game: ^Game, mpos: Vector2, target: rl.RenderTexture2D, dt: f32) {
	rl.BeginTextureMode(target)
	defer rl.EndTextureMode()
	rl.ClearBackground(rl.WHITE)

	if game.play_state == .MainMenu || game.play_state == .MapSel {
		draw_menu_background(game)
	} else {
		rl.ClearBackground(SKY_COLOR)
		draw_parallax_layers(game^)

		rl.BeginMode2D(game.levels[game.lvl_idx].gc)
		draw_tilemap(game.levels[game.lvl_idx].arena.tilemap)
		// draw_segs(game.levels[game.lvl_idx].arena.segments)

		for player in game.levels[game.lvl_idx].players {
			draw_entity(player, game.levels[game.lvl_idx].last_tag)
		}

		for &spring in game.levels[game.lvl_idx].springs {
			draw_spring(&spring)
		}

		rl.EndMode2D()
	}

	commands := build_ui(game, dt)
	renderer.clay_raylib_render(&commands)

	rl.DrawTexturePro(
		game.assets.cursor_tex,
		{0, 0, f32(game.assets.cursor_tex.width), f32(game.assets.cursor_tex.height)},
		{mpos.x, mpos.y, 64, 64},
		{0, 0},
		0,
		rl.WHITE,
	)
}

draw_screen :: proc(target: rl.RenderTexture2D) {
	screen_w := max(f32(rl.GetScreenWidth()), f32(GAME_WIDTH) / 4)
	screen_h := max(f32(rl.GetScreenHeight()), f32(GAME_HEIGHT) / 4)
	scale := min(screen_w / GAME_WIDTH, screen_h / GAME_HEIGHT)

	dest := rl.Rectangle {
		(screen_w - GAME_WIDTH * scale) / 2,
		(screen_h - GAME_HEIGHT * scale) / 2,
		GAME_WIDTH * scale,
		GAME_HEIGHT * scale,
	}

	src := rl.Rectangle{0, 0, GAME_WIDTH, -GAME_HEIGHT}

	rl.BeginDrawing()
	rl.ClearBackground(rl.BLACK)
	rl.DrawTexturePro(target.texture, src, dest, {0, 0}, 0, rl.WHITE)
	rl.EndDrawing()
}

mouse_pos :: proc() -> Vector2 {
	mouse := rl.GetMousePosition()
	screen_w := max(f32(rl.GetScreenWidth()), f32(GAME_WIDTH) / 4)
	screen_h := max(f32(rl.GetScreenHeight()), f32(GAME_HEIGHT) / 4)
	scale := min(screen_w / GAME_WIDTH, screen_h / GAME_HEIGHT)

	offset_x := (screen_w - GAME_WIDTH * scale) / 2
	offset_y := (screen_h - GAME_HEIGHT * scale) / 2

	return Vector2{(mouse.x - offset_x) / scale, (mouse.y - offset_y) / scale}
}

@(private = "file")
draw_entity :: proc(e: Player, immunity: f32) {
	// this is to make sure sign isnt 0, becuase
	// e.orientation is unlikley to ever be -0.002
	sign: f32 = math.sign(e.orientation + 0.002)

	rl.DrawTexturePro(
		e.tex,
		{0, 0, f32(e.tex.width) * sign, f32(e.tex.height)},
		{e.center.x, e.center.y, e.radius * 2, e.radius * 2},
		{e.radius, e.radius},
		e.rotation,
		rl.WHITE,
	)


	if e.tagged && !(immunity > 0 && int(immunity * 10) % 2 == 1) {
		draw_triangle(e)
	}

}

draw_spring :: proc(e: ^Spring) {
	anim_rect := animation_rect(e.animation)
	rl.DrawTexturePro(e.animation.tilesheet, anim_rect, e.collidor, {0, 0}, 0, rl.WHITE)
}

@(private = "file")
draw_triangle :: proc(e: Player) {
	rl.DrawTexture(
		e.triangle_tex,
		i32(e.center.x) - (e.triangle_tex.width / 2) + 1,
		i32(e.center.y) - i32(e.radius * 2.2),
		rl.WHITE,
	)
}

@(private = "file")
draw_segs :: proc(segs: []Segment) {
	for seg in segs {
		randomColor := rl.Color {
			Byte(rl.GetRandomValue(0, 255)),
			Byte(rl.GetRandomValue(0, 255)),
			Byte(rl.GetRandomValue(0, 255)),
			255,
		}
		rl.DrawLineEx(seg.a, seg.b, 1, rl.RED)
	}
}

@(private = "file")
draw_parallax_layers :: proc(game: Game) {
	for layer in game.levels[game.lvl_idx].arena.bg_layers {
		tex_w := f32(layer.tex.width)
		tex_h := f32(layer.tex.height)

		scale := f32(GAME_HEIGHT) / tex_h
		draw_w := tex_w * scale
		draw_h := tex_h * scale

		lcam := rl.Camera2D {
			offset = {f32(GAME_WIDTH) / 2, f32(GAME_HEIGHT) / 2},
			target = {game.levels[game.lvl_idx].gc.target.x * layer.factor, 0},
			zoom   = 1,
		}
		rl.BeginMode2D(lcam)

		half_w := f32(GAME_WIDTH) / 2
		left := lcam.target.x - half_w
		right := lcam.target.x + half_w

		start_x := left - math.mod(left, draw_w) - draw_w

		for x := start_x; x < right + draw_w; x += draw_w {
			rl.DrawTexturePro(
				layer.tex,
				{0, 0, tex_w, tex_h},
				{x, -draw_h / 2, draw_w, draw_h},
				{0, 0},
				0,
				rl.WHITE,
			)
		}

		rl.EndMode2D()
	}
}
