package tag2p5

import "core:c"
import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:mem"
import "core:os"
import "core:strconv"
import "core:strings"
import "ext:renderer"
import rl "vendor:raylib"

new_game :: proc(lvl_idx: int = 0) -> Game {
	levels := make([dynamic]Level)
	arenas_dir := rl.LoadDirectoryFiles(ASSET_DIR + ARENAS_DIR)

	for path in arenas_dir.paths[:arenas_dir.count] {
		parts := strings.split(string(path), "/")
		dirname := parts[len(parts) - 1]
		append(&levels, create_level(dirname))
		delete(parts)
	}

	game := create_game(levels[:], lvl_idx)
	fade_init(&game)
	return game
}

restart_game :: proc(game: ^Game) {
	idx := game.pending_restart_idx
	muted := game.muted
	free_game(game)
	game^ = new_game(idx)
	game.muted = muted
	game.play_state = .Playing
	game.pending_restart_idx = -1
}


update_game :: proc(game: ^Game, dt: f32) {
	update_defferred(game, dt)
	if game.play_state != .Playing {return}
	for &player in game.levels[game.lvl_idx].players {
		update_entity(game, &player, dt)
	}

	resolve_entity_tagging(game, dt)

	lvl := &game.levels[game.lvl_idx]
	arena_w := f32(lvl.arena.tilemap.width) * f32(lvl.arena.tilemap.tile_width)
	arena_h := f32(lvl.arena.tilemap.height) * f32(lvl.arena.tilemap.tile_height)
	update_camera(&lvl.gc, lvl.players, GAME_WIDTH, GAME_HEIGHT, dt, arena_w, arena_h)

	game.levels[game.lvl_idx].game_time -= dt
	if game.levels[game.lvl_idx].game_time < 0.8 {
		game.levels[game.lvl_idx].game_time = 0
		game.play_state = .GameOver
	}

}

update_camera :: proc(
	gc: ^rl.Camera2D,
	players: []Player,
	screen_w, screen_h, dt: f32,
	arena_w, arena_h: f32,
) {
	if len(players) == 0 do return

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

free_game :: proc(game: ^Game) {
	if len(game.levels) == 0 {return}

	for &lvl in game.levels {
		rl.UnloadTexture(lvl.thumb)
		free_arena(&lvl.arena)

		for p in lvl.players {
			rl.UnloadTexture(p.tex)
			rl.UnloadTexture(p.triangle_tex)
		}
		delete(lvl.players)
		delete(lvl.springs)
	}

	delete(game.levels)
	rl.UnloadRenderTexture(game.target)
	rl.UnloadTexture(game.assets.cursor_tex)
	rl.UnloadTexture(game.assets.menu_bg_tex)
	for icons in game.assets.audio_icons {
		if icons.on.id != 0 do rl.UnloadTexture(icons.on)
		if icons.off.id != 0 do rl.UnloadTexture(icons.off)
	}

	for _, sound in game.sounds {
		rl.UnloadSound(sound)
	}
	delete(game.sounds)
}

@(private = "file")
create_level :: proc(dirname: string) -> Level {
	arena_conf_path := fmt.aprintf("%s%s%s/%s.txt", ASSET_DIR, ARENAS_DIR, dirname, dirname)
	arena_buf := make([]Byte, ARENA_BUF_SIZE)
	a: mem.Arena
	mem.arena_init(&a, arena_buf)
	alloc := mem.arena_allocator(&a)

	arena: Arena = {}

	old_alloc := context.allocator
	context.allocator = alloc

	arena_conf, err := os.read_entire_file(arena_conf_path, alloc)
	if err != nil {fmt.panicf("failed to load arena config! %v %v", arena_conf_path, err)}

	lines, errstr := strings.split_lines(string(arena_conf))
	if errstr != nil {fmt.panicf("allocator error! %v", errstr)}

	layers := make([dynamic]ParallaxLayer, alloc)
	ospawns: Ospawns
	thumb: rl.Texture2D
	title: string

	filler_tex := rl.LoadTexture(ASSET_DIR + GAME_DIR + "filler.png")

	for line in lines {
		words := strings.fields(line)
		if len(words) == 0 {
			continue
		}
		term := strings.split(words[0], ":")[0]
		switch term {
		case "name":
			title = strings.join(words[1:], " ")

		case "layer":
			assert(len(words) == 3)
			val32, ok32 := strconv.parse_f32(words[2])
			if !ok32 {
				fmt.panicf("failed to parse float factor for layer %s", words[1])
			}
			append(
				&layers,
				ParallaxLayer {
					tex = rl.LoadTexture(
						fmt.ctprintf("%s%s%s/%s", ASSET_DIR, ARENAS_DIR, dirname, words[1]),
					),
					factor = val32,
				},
			)

		case "tilemap":
			assert(len(words) == 2)
			tmap, errt := load_tilemap(
				fmt.aprintf("%s%s%s/%s", ASSET_DIR, ARENAS_DIR, dirname, words[1]),
				dirname,
				alloc,
			)
			if errt != nil {
				fmt.panicf("an error occured loading the tilemap %w", errt)
			}
			arena.tilemap = tmap
			arena.segments = generate_segments(tmap, alloc)
			ospawns = extract_spawners(&tmap)

		case "thumb":
			assert(len(words) == 2)
			thumbpth := fmt.ctprintf("%s%s%s/%s", ASSET_DIR, ARENAS_DIR, dirname, words[1])
			thumb = rl.LoadTexture(thumbpth)

		case:
			fmt.panicf("unknown arena config key: %s", term)
		}
	}

	append(&layers, ParallaxLayer{tex = filler_tex, factor = 0})

	context.allocator = old_alloc

	arena.bg_layers = layers[:]
	arena.arena_buf = arena_buf
	arena.memarena = a

	cam := rl.Camera2D {
		zoom   = 1,
		offset = {GAME_WIDTH / 2, GAME_HEIGHT / 2},
	}

	pspawns := ospawns.players
	sspawns := ospawns.springs

	players := make([]Player, len(pspawns))
	for player_spawn, i in pspawns {
		pid := i
		ptex := rl.LoadTexture(fmt.ctprintf("%s%splayer_%d.png", ASSET_DIR, ENTITY_DIR, pid))
		ttex := rl.LoadTexture(fmt.ctprintf("%s%striangle_%d.png", ASSET_DIR, ENTITY_DIR, pid))

		players[i] = Player {
			center       = player_spawn,
			vel          = {0, 0},
			radius       = PLAYER_RAD,
			tagged       = i == 0,
			animation    = {},
			tex          = ptex,
			pid          = uint(pid),
			triangle_tex = ttex,
			rotation     = 0,
			grounded     = false,
		}
	}

	springs := make([]Spring, len(sspawns))
	spring_tex := rl.LoadTexture(ASSET_DIR + ENTITY_DIR + "spring.png")
	for spring_spawn, i in sspawns {
		spring_anim := AnimationObj {
			frame_duration = 0.14,
			tile_count     = 4,
			columns        = 4,
			tile_w         = 16,
			tile_h         = 16,
			tilesheet      = spring_tex,
		}

		springs[i] = Spring {
			pos       = spring_spawn,
			refresh   = SPRING_LFT,
			collidor  = {spring_spawn.x, spring_spawn.y, 16, 16},
			force     = 650,
			animation = spring_anim,
		}
	}

	delete(arena_conf_path)

	return Level {
		gc = cam,
		arena = arena,
		players = players[:],
		last_tag = 0,
		game_time = GAME_TIME,
		thumb = thumb,
		title = title,
		springs = springs,
	}
}

free_arena :: proc(arena: ^Arena) {
	rl.UnloadTexture(arena.tilemap.tileset_tex)
	for layer in arena.bg_layers {
		rl.UnloadTexture(layer.tex)
	}
	delete(arena.arena_buf)
}

load_audio_icon :: proc(path: cstring) -> Texture2D {
	if !rl.FileExists(path) do return {}
	return rl.LoadTexture(path)
}

create_game :: proc(levels: []Level, lvl_idx: int, game_time: f32 = GAME_TIME) -> Game {
	main_menu_tex := rl.LoadTexture(ASSET_DIR + GAME_DIR + "bgmenu.png")
	cursor_tex := rl.LoadTexture(ASSET_DIR + GAME_DIR + "cursor.png")

	assets := GameAssets {
		audio_icons = {
			.Music = {
				on = load_audio_icon(ASSET_DIR + GAME_DIR + "music_on.png"),
				off = load_audio_icon(ASSET_DIR + GAME_DIR + "music_off.png"),
			},
			.SFX = {
				on = load_audio_icon(ASSET_DIR + GAME_DIR + "sfx_on.png"),
				off = load_audio_icon(ASSET_DIR + GAME_DIR + "sfx_off.png"),
			},
		},
		menu_bg_tex = main_menu_tex,
		cursor_tex  = cursor_tex,
	}

	game := Game {
		mode                = .Normal,
		play_state          = .MainMenu,
		levels              = levels,
		assets              = assets,
		target              = rl.LoadRenderTexture(GAME_WIDTH, GAME_HEIGHT),
		lvl_idx             = lvl_idx,
		pending_restart_idx = -1,
		suicidal            = false,
	}

	game.sounds[.Jump] = rl.LoadSound(ASSET_DIR + MUSIC_DIR + "boing.ogg")

	return game
}

@(private = "file")
get_maps_json :: proc() -> []string {
	file_list := rl.LoadDirectoryFilesEx(fmt.ctprint(ASSET_DIR), fmt.ctprint(".json"), true)
	file_slice := file_list.paths[:file_list.count]

	out := make([dynamic]string, file_list.count)
	for cstr in file_slice {
		append(&out, string(cstr))
	}

	rl.UnloadDirectoryFiles(file_list)
	return out[:]
}


@(private = "file")
draw_entity :: proc(e: Player) {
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

	if e.tagged {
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
		rl.DrawLineEx(seg.a, seg.b, 1, randomColor)
	}
}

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
		// draw_segs(game.levels[game.lvl_idx].arena.segments)
		draw_tilemap(game.levels[game.lvl_idx].arena.tilemap)

		for player in game.levels[game.lvl_idx].players {
			draw_entity(player)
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

create_music_player :: proc(path: cstring) -> MusicPlayer {
	rl.InitAudioDevice()

	music := rl.LoadMusicStream(path)
	rl.PlayMusicStream(music)

	return MusicPlayer{music = music}
}

update_music :: proc(player: ^MusicPlayer, dt: f32, muted: bool) {
	player.volume += dt / 3.0
	player.volume = min(player.volume, 1.0)

	rl.SetMusicVolume(player.music, muted ? 0 : player.volume)
	rl.UpdateMusicStream(player.music)
}

free_mplayer :: proc(player: MusicPlayer) {
	rl.UnloadMusicStream(player.music)
	rl.CloseAudioDevice()
}

new_mplayer :: proc() -> MusicPlayer {
	return create_music_player(ASSET_DIR + MUSIC_DIR + "menubossa.ogg")
}

play_sound :: proc(game: ^Game, effect: SoundEffect, pitch, volume: f32) {
	if game.muted[.SFX] do return
	sound := game.sounds[effect]

	rl.SetSoundPitch(sound, pitch)
	rl.SetSoundVolume(sound, volume)
	rl.PlaySound(sound)
}

after :: proc(game: ^Game, delay: Timer, action: proc(game: ^Game)) {
	if game.defferred != nil do return
	game.defferred = Defferred {
		action    = action,
		remaining = delay,
	}
}

busy :: proc(game: ^Game) -> bool {
	return game.defferred != nil
}

update_defferred :: proc(game: ^Game, dt: Timer) {
	d, ok := game.defferred.?
	if !ok do return
	d.remaining -= dt
	if d.remaining > 0 {
		game.defferred = d
		return
	}
	game.defferred = nil
	d.action(game)
}
