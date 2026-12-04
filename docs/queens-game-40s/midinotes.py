import mido
def notes(path):
    m = mido.MidiFile(path)
    out = []
    for ti, tr in enumerate(m.tracks):
        pass
    # merged playback in seconds, per track via channel+track
    for ti, tr in enumerate(m.tracks):
        name = tr.name
        t = 0; tempo_map = None
    # use mido's merged time conversion per track: build tempo map from all tracks
    tempos = []
    for tr in m.tracks:
        tick = 0
        for msg in tr:
            tick += msg.time
            if msg.type == 'set_tempo': tempos.append((tick, msg.tempo))
    tempos.sort()
    if not tempos or tempos[0][0] != 0: tempos.insert(0, (0, 500000))
    def sec(tick):
        s = 0.0; prev_t, prev_tempo = 0, tempos[0][1]
        for t, tp in tempos[1:]:
            if t >= tick: break
            s += (t - prev_t) * prev_tempo / 1e6 / m.ticks_per_beat
            prev_t, prev_tempo = t, tp
        return s + (tick - prev_t) * prev_tempo / 1e6 / m.ticks_per_beat
    for ti, tr in enumerate(m.tracks):
        tick = 0; on = {}; prog = {}
        for msg in tr:
            tick += msg.time
            if msg.type == 'program_change': prog[msg.channel] = msg.program
            if msg.type == 'note_on' and msg.velocity > 0:
                on.setdefault((msg.channel, msg.note), []).append((tick, msg.velocity))
            elif msg.type in ('note_off', 'note_on') and (msg.channel, msg.note) in on and on[(msg.channel, msg.note)]:
                st, vel = on[(msg.channel, msg.note)].pop(0)
                out.append(dict(track=ti, name=tr.name, ch=msg.channel, prog=prog.get(msg.channel), on=sec(st), off=sec(tick), pitch=msg.note, vel=vel))
    return m, tempos, out
