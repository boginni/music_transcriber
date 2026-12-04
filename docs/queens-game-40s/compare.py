import json, sys, os
from collections import defaultdict
import mido
sys.path.insert(0, os.path.dirname(__file__))
from midinotes import notes as midi_notes

END = 40.16
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
JOBS = {
    'raw_mix': 'd14a0744a109',
    'demucs_stems': 'dec8ebc8f590',
    'sam_6_with_voice_drums': 'ca58c4bf6b2b',
    'sam_5_with_timpani': 'aad374fae495',
}
DRUMS = {'drums'}

def from_ref(path):
    _, _, ns = midi_notes(path)
    parts = defaultdict(list)
    for n in ns:
        if n['on'] < END:
            name = 'drums' if n['ch'] == 9 else n['name'].replace(' Left Hand', '').replace(' Right Hand', '')
            parts[name].append((n['on'], min(n['off'], END), n['pitch'], n['vel']))
    return dict(parts)

def from_job(job):
    v = json.load(open(f'output/{job}/versions/0001.json'))
    return {p: [(e['onset_time'], e['offset_time'], e['midi_note'], 80) for e in ev if e['onset_time'] < END]
            for p, ev in v.items()}

def write(parts, path, programs):
    m = mido.MidiFile(ticks_per_beat=480)
    tempo = 500000
    ch = 0
    for name, ns in parts.items():
        tr = mido.MidiTrack(); m.tracks.append(tr)
        tr.append(mido.MetaMessage('track_name', name=name, time=0))
        if name in DRUMS: c = 9
        else:
            c = ch; ch += 1
            if ch == 9: ch += 1
            tr.append(mido.Message('program_change', channel=c, program=programs.get(name, 0), time=0))
        ev = []
        for on, off, p, vel in ns:
            ev.append((on, 1, mido.Message('note_on', channel=c, note=p, velocity=vel)))
            ev.append((max(off, on + 0.02), 0, mido.Message('note_off', channel=c, note=p, velocity=0)))
        ev.sort(key=lambda x: (x[0], x[1]))
        last = 0
        for t, _, msg in ev:
            tick = round(mido.second2tick(t, 480, tempo))
            tr.append(msg.copy(time=tick - last)); last = tick
    m.save(path)

def match(est, ref, tol=0.05, key=lambda p: p):
    by = defaultdict(list)
    for on, *_ , p, _v in [(n[0], n[2], n[2], n[3]) for n in ref]:
        pass
    rb, eb = defaultdict(list), defaultdict(list)
    for n in ref: rb[key(n[2])].append(n[0])
    for n in est: eb[key(n[2])].append(n[0])
    hits = 0
    for k in rb:
        r = sorted(rb[k]); e = sorted(eb.get(k, [])); i = j = 0
        while i < len(r) and j < len(e):
            if abs(r[i] - e[j]) <= tol: hits += 1; i += 1; j += 1
            elif e[j] < r[i]: j += 1
            else: i += 1
    return hits

def prf(est, ref, **kw):
    h = match(est, ref, **kw)
    p = h / len(est) if est else 0; r = h / len(ref) if ref else 0
    return p, r, (2 * p * r / (p + r) if p + r else 0)

def pitched(parts): return [n for k, ns in parts.items() if k not in DRUMS for n in ns]
def drums(parts): return [(n[0], n[1], 0, 0) for n in parts.get('drums', [])]

refs = {'songscription': from_ref('../docs/songscription.mid'), 'pianolyze': from_ref('../docs/pianolyze.mid')}
runs = {k: from_job(j) for k, j in JOBS.items()}
for name, parts in refs.items():
    write(parts, f'{OUT}/{name}.mid', {})
for name, job in JOBS.items():
    programs = json.load(open(f'output/{job}/job.json'))['programs']
    write(runs[name], f'{OUT}/{name}.mid', programs)

allm = {**{f'[{k}]': v for k, v in refs.items()}, **runs}
res = {}
for ref_name in refs:
    ref = refs[ref_name]
    for name, parts in allm.items():
        if name == f'[{ref_name}]': continue
        est = pitched(parts)
        res[(ref_name, name)] = dict(
            notes=len(est),
            exact=prf(est, pitched(ref)),
            loose=prf(est, pitched(ref), tol=0.1),
            chroma=prf(est, pitched(ref), key=lambda p: p % 12),
            drums=prf(drums(parts), drums(ref)) if drums(parts) and drums(ref) else None,
            per_part={k: prf(est, ns)[1] for k, ns in ref.items() if k not in DRUMS},
        )
json.dump({f'{a}|{b}': v for (a, b), v in res.items()}, open(f'{OUT}/scores.json', 'w'), indent=1)
counts = {n: {k: len(v) for k, v in p.items()} for n, p in allm.items()}
json.dump(counts, open(f'{OUT}/note_counts.json', 'w'), indent=1)
for ref_name in refs:
    print(f'\n=== against {ref_name} ({len(pitched(refs[ref_name]))} pitched notes) ===')
    print(f'{"method":26s} {"notes":>5s}  P     R     F1  | F1@100ms | F1 any-octave | drums F1')
    for (r, name), v in res.items():
        if r != ref_name: continue
        d = v['drums']
        print(f'{name:26s} {v["notes"]:5d} {v["exact"][0]:.2f}  {v["exact"][1]:.2f}  {v["exact"][2]:.2f} |   {v["loose"][2]:.2f}   |     {v["chroma"][2]:.2f}      | {d[2]:.2f}' if d else
              f'{name:26s} {v["notes"]:5d} {v["exact"][0]:.2f}  {v["exact"][1]:.2f}  {v["exact"][2]:.2f} |   {v["loose"][2]:.2f}   |     {v["chroma"][2]:.2f}      |  -')
    print('  recall per reference part:')
    parts = [k for k in refs[ref_name] if k not in DRUMS]
    print(f'  {"method":24s} ' + ' '.join(f'{k[:13]:>13s}' for k in parts))
    print(f'  {"(notes)":24s} ' + ' '.join(f'{len(refs[ref_name][k]):13d}' for k in parts))
    for (r, name), v in res.items():
        if r == ref_name:
            print(f'  {name:24s} ' + ' '.join(f'{v["per_part"][k]:13.2f}' for k in parts))
print('\ncounts', json.dumps(counts))
