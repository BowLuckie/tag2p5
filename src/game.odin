package tag2p5

import rl "vendor:raylib"

new_game :: proc(lvl_idx: int = 0) -> Game {
	assets := load_assets()
	game := Game {
		mode                = .Normal,
		play_state          = .MainMenu,
		levels              = load_levels(assets),
		assets              = assets,
		muted               = load_audio_settings(),
		target              = rl.LoadRenderTexture(GAME_WIDTH, GAME_HEIGHT),
		lvl_idx             = lvl_idx,
		pending_restart_idx = -1,
		suicidal            = false,
	}

	load_sounds(&game)
	fade_init(&game)
	return game
}

restart_game :: proc(game: ^Game) {
	game.lvl_idx = game.pending_restart_idx
	game.play_state = .Playing
	game.pending_restart_idx = -1

	reset_level(&game.levels[game.lvl_idx])
}

update_game :: proc(game: ^Game, dt: f32) {
	if !rl.IsWindowFocused() && game.play_state == .Playing {
		game.play_state = .Paused
	}
	if game.play_state != .Playing {return}
	lvl := &game.levels[game.lvl_idx]
	for &player in lvl.players {
		update_player(game, &player, dt)
	}

	for &spring in game.levels[game.lvl_idx].springs {
		update_spring(game, &spring, dt)
	}

	resolve_entity_tagging(game, dt)

	update_camera(lvl, dt)

	lvl.game_time -= dt
	if lvl.game_time <= 0 {
		game.play_state = .GameOver
	}
}

free_game :: proc(game: ^Game) {
	free_levels(game.levels)
	rl.UnloadRenderTexture(game.target)
	free_game_assets(game.assets)
	free_sounds(game)
}

update_spring :: proc(game: ^Game, spring: ^Spring, dt: f32) {
	if spring.animation.frame > 0 {
		update_animation(&spring.animation, dt)
	}

	update_animation(&spring.animation, 0)

	spring.refresh -= dt


}
