## Unreleased

- `https`, the hint of the URL field.

## 0.0.1

- Transcriber and lab strings renamed to keys that spell out their English text, with `x`, `y`, `z`, `w` placeholders (`lab_run` → `extract_x_pending`, `bar_x` keeps its name).
- `this_link_is_not_valid`, for screens opened from a broken link.
- `instrument_sounds`, `soundfont`, `simple_synth` and their tooltips, for choosing how parts are played.
- `written_on_a_percussion_staff` replaces `drums_for_playback_only`: drums are now transcribed.
- `write_the_drums` and its tooltip, for transcribing the drums of an older transcription.
- `do_re_mi_fa_sol_la_si`, `c_d_e` and `do_re_mi`, for choosing letter or solfège note names; `c_d_e_f_g_a_b` is now letters in Portuguese too, as its key says.
- `x_is_already_running_on_the_gpu`, `the_gpu_is_free_now`, `x_ended_or_was_cancelled`, `cancel_it` and `try_again`, for a GPU task refused while another runs.
- Strings for describing your own instruments to isolate (`your_instruments`, `description_for_sam`, `transcribe_as`, `any_instrument`, `add_instrument`, `remove`, `x_transcribed_as_y` and the help texts).
- `transcribe_demucs_stems` and its tooltip, for transcribing Demucs stems without detecting instruments first.
- `back_one_bar` and `forward_one_bar`, for the sheet player jumping by bars.
- Server process controls: `start_server`, `stop_server`, `restart_server`, `starting_server`, `stopping_server`, `the_server_was_started_outside_the_app`, `server_stopped_code_x`, `server_log`.
- Tempo picked in BPM instead of percent: `type_the_tempo_to_play_at`, `one_bpm_slower`, `one_bpm_faster`, `back_to_the_original_tempo_x_bpm`, `playback_tempo`, `bpm`, `the_original_is_x_bpm`, `use_this_tempo`, `recordings_are_silent_at_x_bpm`; `playback_speed`, `x_percent_y_bpm` and `recordings_are_silent_at_x_percent` removed.
