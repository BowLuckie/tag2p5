package tag2p5

import "core:fmt"
import "core:math/rand"
import "core:mem"
import "core:os"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

load_levels :: proc(assets: GameAssets) -> []Level {
	levels := make([dynamic]Level)
	arenas_dir := rl.LoadDirectoryFiles(ASSET_DIR + ARENAS_DIR)
	defer rl.UnloadDirectoryFiles(arenas_dir)

	for path in arenas_dir.paths[:arenas_dir.count] {
		dirname := os.base(string(path))
		append(&levels, create_level(dirname, assets))
	}

	return levels[:]
}

@(private = "file")
create_level :: proc(dirname: string, game_assets: GameAssets) -> Level {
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
			tmap, segments, spawns, errt := load_tilemap(
				fmt.aprintf("%s%s%s/%s", ASSET_DIR, ARENAS_DIR, dirname, words[1]),
				dirname,
				alloc,
			)
			if errt != nil {
				fmt.panicf("Cannot load tilemap %s: %v", words[1], errt)
			}
			arena.tilemap = tmap
			arena.segments = segments
			ospawns = spawns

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

	pspawns := ospawns.players
	sspawns := ospawns.springs

	players := make([]Player, len(pspawns))
	for _, i in pspawns {
		pid := i
		ptex := rl.LoadTexture(fmt.ctprintf("%s%splayer_%d.png", ASSET_DIR, ENTITY_DIR, pid))
		ttex := rl.LoadTexture(fmt.ctprintf("%s%striangle_%d.png", ASSET_DIR, ENTITY_DIR, pid))

		players[i] = Player {
			pid          = uint(pid),
			triangle_tex = ttex,
			tex          = ptex,
		}
	}

	springs := make([]Spring, len(sspawns))
	spring_anim := AnimationObj {
		tilesheet      = game_assets.spring_tex,
		frame_duration = 0.06,
		tile_count     = 4,
		columns        = 4,
		tile_w         = 16,
		tile_h         = 16,
	}

	for _, i in sspawns {
		springs[i] = Spring {
			animation = spring_anim,
		}
	}

	lvl := Level {
		players       = players[:],
		springs       = springs,
		thumb         = thumb,
		title         = title,
		entity_spawns = ospawns,
		arena         = arena,
	}

	delete(arena_conf_path)
	reset_level(&lvl)

	return lvl
}

reset_level :: proc(lvl: ^Level) {
	lvl.game_time = GAME_TIME
	lvl.last_tag = 0

	lvl.gc = rl.Camera2D {
		zoom   = 1,
		offset = {GAME_WIDTH / 2, GAME_HEIGHT / 2},
	}

	index := len(lvl.players) > 0 ? rand.int_max(len(lvl.players)) : -1
	for &p, i in lvl.players {
		reset_player(&p, lvl.entity_spawns.players[i], i == index)
	}
	for &s, i in lvl.springs {
		reset_spring(&s, lvl.entity_spawns.springs[i])
	}
}

reset_player :: proc(player: ^Player, spawn: Vector2, tagged: bool) {
	player.center = spawn
	player.vel = {0, 0}
	player.radius = PLAYER_RAD
	player.tagged = tagged
	player.animation = {}
	player.rotation = 0
	player.grounded = false
	player.coyote_time = 0
	player.orientation = 0
}

reset_spring :: proc(spring: ^Spring, spawn: Vector2) {
	spring.animation.frame = 0
	spring.animation.frame_time = 0
	spring.collidor = {spawn.x, spawn.y, 16, 16}
	spring.pos = spawn
	spring.refresh = SPRING_LFT
	spring.force = 650
}

free_levels :: proc(levels: []Level) {
	for &lvl in levels {
		rl.UnloadTexture(lvl.thumb)
		free_arena(&lvl.arena)

		for p in lvl.players {
			rl.UnloadTexture(p.tex)
			rl.UnloadTexture(p.triangle_tex)
		}
		delete(lvl.players)
		delete(lvl.springs)
	}

	delete(levels)
}

free_arena :: proc(arena: ^Arena) {
	rl.UnloadTexture(arena.tilemap.tileset_tex)
	for layer in arena.bg_layers {
		rl.UnloadTexture(layer.tex)
	}
	delete(arena.arena_buf)
}
