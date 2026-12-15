package tag2p5

import "core:fmt"
import "core:os"
import rl "vendor:raylib"

load_audio_settings :: proc() -> [AudioChannel]bool {
	config := ASSET_DIR + MUSIC_DIR
	path := fmt.tprintf("%s/audio.bin", config)
	data, read_err := os.read_entire_file(path, context.temp_allocator)
	if read_err != nil || len(data) != 1 || data[0] > 3 do return {}
	return {.Music = data[0] & 1 != 0, .SFX = data[0] & 2 != 0}
}

save_audio_settings :: proc(muted: [AudioChannel]bool) -> os.Error {
	config := ASSET_DIR + MUSIC_DIR
	dir := fmt.tprintf("%s/", config)
	if err := os.mkdir_all(dir); err != nil && err != .Exist do return err
	data := [1]u8{u8(muted[.Music]) | (u8(muted[.SFX]) << 1)}
	return os.write_entire_file(fmt.tprintf("%s/audio.bin", dir), data[:])
}

new_mplayer :: proc() -> MusicPlayer {
	return create_music_player(ASSET_DIR + MUSIC_DIR + "menubossa.ogg")
}

create_music_player :: proc(path: cstring) -> MusicPlayer {
	rl.InitAudioDevice()

	music := rl.LoadMusicStream(path)
	rl.SetMusicVolume(music, 0)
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
	game.sounds[.Hover] = rl.LoadSound(ASSET_DIR + MUSIC_DIR + "hover.ogg")
	game.sounds[.Click] = rl.LoadSound(ASSET_DIR + MUSIC_DIR + "click.ogg")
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
	if err := save_audio_settings(game.muted); err != nil {
		log_debug("Could not save audio settings:", err)
	}
}

play_sound :: proc(game: ^Game, effect: SoundEffect, pitch, volume: f32) {
	if game.muted[.SFX] do return
	sound := game.sounds[effect]

	rl.SetSoundPitch(sound, pitch)
	rl.SetSoundVolume(sound, volume)
	rl.PlaySound(sound)
}
