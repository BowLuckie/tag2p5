package tag2p5

import "ext:renderer"
import rl "vendor:raylib"

main :: proc() {
	when ODIN_DEBUG {
		ctx := context
		tracking_allocator_start(&ctx)
		context = ctx
	}

	init_raylib()

	clay_arena := create_clay_arena()
	music_player := new_mplayer()
	game := new_game()

	defer {
		free_fonts(renderer.raylib_fonts)
		free_game(&game)
		rl.CloseWindow()
		delete(clay_arena.memory[:clay_arena.capacity])
		delete(renderer.raylib_fonts)
		free_mplayer(music_player)
	}

	for !rl.WindowShouldClose() {
		defer free_all(context.temp_allocator)
		dt := rl.GetFrameTime()

		update_clay(dt)
		handle_keypresses(&game)
		update_game(&game, dt)

		fade_update(&game, dt)
		render_game(&game, mouse_pos(), game.target, dt)
		draw_screen(game.target)

		update_music(&music_player, dt, game.muted[.Music])

		if game.suicidal {
			break
		}

		if game.pending_restart_idx >= 0 {
			restart_game(&game)
		}
	}
}
