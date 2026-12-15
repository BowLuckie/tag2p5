package tag2p5

import "core:fmt"
import "core:math"
import clay "ext:clay"
import "ext:renderer"
import rl "vendor:raylib"

draw_menu_background :: proc(game: ^Game) {
	bg := game.assets.menu_bg_tex
	rl.DrawTexturePro(
		bg,
		{0, 0, f32(bg.width), f32(bg.height)},
		{0, 0, GAME_WIDTH, GAME_HEIGHT},
		{},
		0,
		rl.WHITE,
	)
	if game.play_state != .MainMenu do return

	font := renderer.raylib_fonts[TITLE_FONT_ID].font
	size: f32 = 440
	width := rl.MeasureTextEx(font, "TAG 2.5", size, 0).x
	pos := Vector2{(GAME_WIDTH - width) / 2, 164 + 14 * math.sin(f32(rl.GetTime()) * 2)}

	for y in -2 ..= 4 {
		for x in -2 ..= 2 {
			offset := Vector2{f32(x) * 8.6, f32(y) * 8.7}
			rl.DrawTextEx(
				font,
				"TAG 2.5",
				pos + offset,
				size,
				0,
				renderer.clay_color_to_rl_color(INK),
			)
		}
	}
	rl.DrawTextEx(font, "TAG", pos, size, 0, renderer.clay_color_to_rl_color(CREAM))
	pos.x += rl.MeasureTextEx(font, "TAG ", size, 0).x
	rl.DrawTextEx(font, "2.5", pos, size, 0, renderer.clay_color_to_rl_color(SUN))
}

fixed :: proc(w, h: f32) -> clay.Sizing {
	return {width = clay.SizingFixed(w), height = clay.SizingFixed(h)}
}

fill :: proc() -> clay.Sizing {
	return {width = clay.SizingGrow(), height = clay.SizingGrow()}
}

opacity :: proc(color: clay.Color, a: f32) -> clay.Color {
	return {color.r, color.g, color.b, color.a * a}
}

label :: proc(text: string, size: u16, color: clay.Color = CREAM) {
	clay.Text(text, clay.TextElementConfig{fontSize = size, textColor = color})
}

button :: proc(
	game: ^Game,
	text: string,
	index: int,
	width: f32 = 800,
	a: f32 = 1,
	outline: bool = false,
	icon: ^Texture2D = nil,
) -> bool {
	id := ID(text)
	hover := clay.PointerOver(id)
	if hover do game.hovered_button = text
	if hover && !fade_busy(game) {
		if rl.IsMouseButtonPressed(.LEFT) do game.pressed_button = text
		if index >= 0 && (rl.GetMouseDelta() != {} || game.pressed_button == text) {
			game.menu_index = index
		}
	}
	selected := index == game.menu_index || (index < 0 && hover)
	pressed := hover && game.pressed_button == text
	clicked := !fade_busy(game) && pressed && rl.IsMouseButtonReleased(.LEFT)
	if icon != nil {
		size: f32 = pressed ? 96 : selected || hover ? 128 : 112
		if UI(id)(
		clay.ElementDeclaration {
			layout = {sizing = fixed(width, width), childAlignment = {x = .Center, y = .Center}},
		},
		) {
			if UI()(
			clay.ElementDeclaration {
				layout = {sizing = fixed(size, size)},
				image = {imageData = icon},
				overlayColor = {255, 255, 255, 255 * a},
			},
			) {}
		}
		return clicked
	}
	depth: u16 = pressed ? 10 : hover ? 34 : 24
	if UI(id)(
	clay.ElementDeclaration{layout = {sizing = fixed(width, 190), padding = {top = 34 - depth}}},
	) {
		if UI()(
		clay.ElementDeclaration {
			layout = {
				sizing = fill(),
				padding = {left = 10, right = 10, top = 10, bottom = depth},
			},
			backgroundColor = opacity(INK, a),
			cornerRadius = clay.CornerRadiusAll(44),
		},
		) {
			if UI()(
			clay.ElementDeclaration {
				layout = {
					sizing = fill(),
					childAlignment = {x = .Center, y = .Center},
					childGap = 18,
				},
				backgroundColor = opacity(selected ? SUN : CREAM, a),
				cornerRadius = clay.CornerRadiusAll(34),
			},
			) {
				if outline {
					for _ in 0 ..< 2 {
						if UI()(
						clay.ElementDeclaration {
							layout = {sizing = fixed(22, 68)},
							backgroundColor = INK,
						},
						) {}
					}
				} else {
					label(text, 88, opacity(INK, a))
				}
			}
		}
	}
	return clicked
}

audio_button_start :: proc(state: GameState) -> int {
	if state == .MainMenu do return 2
	if state == .Paused do return 3
	return -1
}

ui_audio_buttons :: proc(game: ^Game, a: f32) {
	if UI(ID("audio_buttons"))(
	clay.ElementDeclaration {
		layout = {childGap = 24},
		floating = {
			attachTo = .Root,
			attachment = {element = .RightTop, parent = .RightTop},
			offset = {-40, 16},
		},
	},
	) {
		for &icons, channel in game.assets.audio_icons {
			muted := game.muted[channel]
			icon := muted ? &icons.off : &icons.on
			text := channel == .Music ? "MUSIC" : "SFX"
			index := audio_button_start(game.play_state) + int(channel)
			if button(game, text, index, 144, a, icon = icon) {
				choose(game, index)
			}
		}
	}
}

build_ui :: proc(game: ^Game, dt: f32) -> clay.ClayArray(clay.RenderCommand) {
	previous_hover := game.hovered_button
	game.hovered_button = ""
	clay.BeginLayout()
	switch game.play_state {
	case .MainMenu:
		if UI()(
		clay.ElementDeclaration {
			layout = {
				sizing = fill(),
				layoutDirection = .TopToBottom,
				childAlignment = {x = .Center, y = .Bottom},
				padding = {left = 1340, bottom = 200},
				childGap = 32,
			},
		},
		) {
			if button(game, "PLAY", 0, 900) do choose(game, 0)
			if button(game, "QUIT", 1, 900) do choose(game, 1)
		}
	case .MapSel:
		ui_map_select(game)
	case .Playing:
		ui_hud(game)
	case .Paused, .GameOver:
		ui_overlay(game)
	}
	if audio_button_start(game.play_state) >= 0 {
		ui_audio_buttons(game, game.play_state == .Paused ? fade_overlay_alpha(game) : 1)
	}
	if a := fade_black_alpha(game); a > 0 {
		if UI()(
		clay.ElementDeclaration {
			layout = {sizing = fill()},
			backgroundColor = {0, 0, 0, 255 * a},
			floating = {attachTo = .Root, zIndex = 1000},
		},
		) {}
	}
	if game.hovered_button != "" && game.hovered_button != previous_hover &&
	   rl.GetMouseDelta() != {} && !fade_busy(game) && !rl.IsMouseButtonDown(.LEFT) {
		play_sound(game, .Hover, 1, 0.16)
	}
	if !rl.IsMouseButtonDown(.LEFT) do game.pressed_button = ""
	return clay.EndLayout(dt)
}

ui_map_select :: proc(game: ^Game) {
	level := &game.levels[game.lvl_idx]
	multiple := len(game.levels) > 1
	if UI()(
	clay.ElementDeclaration {
		layout = {
			sizing = fill(),
			layoutDirection = .TopToBottom,
			childAlignment = {x = .Center, y = .Center},
			childGap = 56,
		},
		backgroundColor = opacity(INK, 0.84),
	},
	) {
		label("CHOOSE AN ARENA", 148, SUN)
		if UI()(
		clay.ElementDeclaration{layout = {childGap = 72, childAlignment = {y = .Center}}},
		) {
			if multiple && button(game, "<", -1, 190) do cycle_map(game, -1)
			if UI(ID("preview"))(
			clay.ElementDeclaration {
				layout = {
					layoutDirection = .TopToBottom,
					padding = clay.PaddingAll(28),
					childAlignment = {x = .Center},
					childGap = 16,
				},
				backgroundColor = clay.Hovered() ? SUN : CREAM,
				cornerRadius = clay.CornerRadiusAll(28),
			},
			) {
				if UI()(
				clay.ElementDeclaration {
					layout = {sizing = fixed(640, 640)},
					image = {imageData = &level.thumb},
				},
				) {}
				label(level.title, 84, INK)
				if clay.Hovered() {
					game.hovered_button = "preview"
					if rl.IsMouseButtonPressed(.LEFT) && !fade_busy(game) do choose(game, 0)
				}
			}
			if multiple && button(game, ">", -1, 190) do cycle_map(game, 1)
		}
		label("Don't be it when time runs out!", 74)
		if UI()(clay.ElementDeclaration{layout = {childGap = 132}}) {
			for &p, i in level.players {
				if i >= 2 do break
				if UI()(
				clay.ElementDeclaration{layout = {childAlignment = {y = .Center}, childGap = 24}},
				) {
					if UI()(
					clay.ElementDeclaration {
						layout = {sizing = fixed(112, 112)},
						image = {imageData = &p.tex},
					},
					) {}
					label(i == 0 ? "P1   WASD" : "P2   Arrow keys", 72)
				}
			}
		}
		if UI()(clay.ElementDeclaration{layout = {childGap = 40}}) {
			if button(game, "BACK", 1, 560) do choose(game, 1)
			if button(game, "START", 0, 680) do choose(game, 0)
		}
	}
}

ui_hud :: proc(game: ^Game) {
	level := &game.levels[game.lvl_idx]
	t := i32(math.ceil(level.game_time))
	if UI()(
	clay.ElementDeclaration {
		layout = {sizing = fill(), padding = {top = 40}, childAlignment = {x = .Center}},
	},
	) {
		if UI()(
		clay.ElementDeclaration {
			layout = {
				sizing = fixed(350, 148),
				childGap = 24,
				childAlignment = {x = .Center, y = .Center},
			},
			cornerRadius = clay.CornerRadiusAll(50),
		},
		) {
			for &p in level.players {
				if !p.tagged do continue
				if UI()(
				clay.ElementDeclaration {
					layout = {sizing = fixed(96, 96)},
					image = {imageData = &p.tex},
				},
				) {}
			}
			label(fmt.tprintf("%02d", t), 106, t <= 10 ? SUN : CREAM)
		}
	}
	if UI()(
	clay.ElementDeclaration {
		floating = {
			attachTo = .Root,
			attachment = {element = .RightTop, parent = .RightTop},
			offset = {-40, 16},
		},
	},
	) {
		if button(game, "pause", -1, 168, outline = true) do choose(game, 0)
	}
}

ui_overlay :: proc(game: ^Game) {
	a := fade_overlay_alpha(game)
	paused := game.play_state == .Paused
	if UI()(
	clay.ElementDeclaration {
		layout = {
			sizing = fill(),
			layoutDirection = .TopToBottom,
			childGap = 30,
			childAlignment = {x = .Center, y = .Center},
		},
		backgroundColor = opacity(INK, 0.82 * a),
	},
	) {
		label(paused ? "PAUSED" : "TIME'S UP!", 184, opacity(SUN, a))
		if paused {
			if button(game, "RESUME", 0, 880, a) do choose(game, 0)
		} else {
			for &p in game.levels[game.lvl_idx].players {
				if !p.tagged do continue
				if UI()(
				clay.ElementDeclaration{layout = {childGap = 28, childAlignment = {y = .Center}}},
				) {
					if UI()(
					clay.ElementDeclaration {
						layout = {sizing = fixed(150, 150)},
						image = {imageData = &p.tex},
						overlayColor = {255, 255, 255, 255 * a},
					},
					) {}
					label(fmt.tprintf("Player %d was it!", p.pid + 1), 96, opacity(CREAM, a))
				}
			}
		}
		restart := paused ? 1 : 0
		if button(game, paused ? "RESTART" : "REMATCH", restart, 880, a) do choose(game, restart)
		if button(game, "MAIN MENU", restart + 1, 880, a) do choose(game, restart + 1)
	}
}

cycle_map :: proc(game: ^Game, direction: int) {
	if len(game.levels) > 1 do play_sound(game, .Click, 1, 0.36)
	game.lvl_idx = (game.lvl_idx + direction + len(game.levels)) % len(game.levels)
	game.menu_index = 0
}

choose :: proc(game: ^Game, index: int) {
	defer play_sound(game, .Click, 1, 0.36)
	game.pressed_button = ""
	start := audio_button_start(game.play_state)
	if start >= 0 && index >= start {
		toggle_audio(game, AudioChannel(index - start))
		return
	}
	game.menu_index = 0
	switch game.play_state {
	case .MainMenu:
		if index == 0 {
			game.play_state = .MapSel
		} else {
			cover_then(game, proc(g: ^Game) {g.suicidal = true})
		}
	case .MapSel:
		if index == 0 {
			game.pending_restart_idx = game.lvl_idx
		} else {
			game.play_state = .MainMenu
		}
	case .Playing:
		game.play_state = .Paused
	case .Paused, .GameOver:
		paused := game.play_state == .Paused
		if paused && index == 0 {
			leave_overlay(game, proc(g: ^Game) {g.play_state = .Playing})
		} else if index == (paused ? 1 : 0) {
			cover_then(game, proc(g: ^Game) {g.pending_restart_idx = g.lvl_idx})
		} else {
			cover_then(game, proc(g: ^Game) {g.play_state = .MainMenu})
		}
	}
}

// handles global naviagation keybinds, not movement for players
handle_keypresses :: proc(game: ^Game) {
	if fade_busy(game) do return
	if rl.IsKeyPressed(.ESCAPE) {
		choose(game, game.play_state == .Paused ? 0 : 1)
		return
	}
	if game.play_state == .Playing do return
	if game.play_state == .MapSel {
		if rl.IsKeyPressed(.LEFT) || rl.GetMouseWheelMove() > 0 do cycle_map(game, -1)
		if rl.IsKeyPressed(.RIGHT) || rl.GetMouseWheelMove() < 0 do cycle_map(game, 1)
	}
	start := audio_button_start(game.play_state)
	count := start >= 0 ? start + len(AudioChannel) : 2
	previous_index := game.menu_index
	if rl.IsKeyPressed(.UP) do game.menu_index = (game.menu_index + count - 1) % count
	if rl.IsKeyPressed(.DOWN) || rl.IsKeyPressed(.TAB) do game.menu_index = (game.menu_index + 1) % count
	if game.menu_index != previous_index do play_sound(game, .Hover, 1, 0.16)
	if rl.IsKeyPressed(.ENTER) || rl.IsKeyPressed(.SPACE) do choose(game, game.menu_index)
}
