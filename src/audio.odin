package tag2p5

import rl "vendor:raylib"

new_mplayer :: proc() -> MusicPlayer {
	return create_music_player(ASSET_DIR + MUSIC_DIR + "menubossa.ogg")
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

load_sounds :: proc(game: ^Game) {
	game.sounds[.Jump] = rl.LoadSound(ASSET_DIR + MUSIC_DIR + "boing.ogg")
}

free_sounds :: proc(game: ^Game) {
	for _, sound in game.sounds do rl.UnloadSound(sound)
	delete(game.sounds)
}

toggle_audio :: proc(game: ^Game, channel: AudioChannel) {
	game.muted[channel] = !game.muted[channel]
	if channel == .SFX && game.muted[channel] {
		for _, sound in game.sounds do rl.StopSound(sound)
	}
}

play_sound :: proc(game: ^Game, effect: SoundEffect, pitch, volume: f32) {
	if game.muted[.SFX] do return
	sound := game.sounds[effect]

	rl.SetSoundPitch(sound, pitch)
	rl.SetSoundVolume(sound, volume)
	rl.PlaySound(sound)
}
