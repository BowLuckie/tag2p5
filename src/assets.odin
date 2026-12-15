package tag2p5

import "ext:renderer"
import rl "vendor:raylib"

load_assets :: proc() -> GameAssets {
	main_menu_tex := rl.LoadTexture(ASSET_DIR + GAME_DIR + "bgmenu.png")
	cursor_tex := rl.LoadTexture(ASSET_DIR + GAME_DIR + "cursor.png")
	spring_tex := rl.LoadTexture(ASSET_DIR + ENTITY_DIR + "spring.png")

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
		cursor_tex = cursor_tex,
		spring_tex = spring_tex,
	}

	return assets
}

load_audio_icon :: proc(path: cstring) -> Texture2D {
	if !rl.FileExists(path) do return {}
	return rl.LoadTexture(path)
}

free_game_assets :: proc(assets: GameAssets) {
	rl.UnloadTexture(assets.cursor_tex)
	rl.UnloadTexture(assets.menu_bg_tex)
	rl.UnloadTexture(assets.spring_tex)
	for icons in assets.audio_icons {
		if icons.on.id != 0 do rl.UnloadTexture(icons.on)
		if icons.off.id != 0 do rl.UnloadTexture(icons.off)
	}
}

free_fonts :: proc(fonts: [dynamic]renderer.Raylib_Font) {
	for f in fonts {
		rl.UnloadFont(f.font)
	}
}
