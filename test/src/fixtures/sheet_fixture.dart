/// A sheet as the server sends it (see server/server.py `_make_sheet`):
/// a piano (grand staff, 2 staves) and a bass, [bars] bars of 4/4. In each
/// bar: a note, a rest, then a half-note chord tied into the next bar.
Map<String, dynamic> sheetJson({int bars = 8, String id = 'abcdef012345'}) {
  List<List<Map<String, dynamic>>> measures(int octave) => [
    for (var b = 0; b < bars; b++)
      [
        {
          'o': 0,
          'd': 1,
          'type': 'quarter',
          'dots': 0,
          'rest': false,
          'notes': [
            [0, octave, 0, '', b == 0 ? '' : 'stop'],
          ],
        },
        {
          'o': 1,
          'd': 1,
          'type': 'quarter',
          'dots': 0,
          'rest': true,
          'notes': [],
        },
        {
          'o': 2,
          'd': 2,
          'type': 'half',
          'dots': 0,
          'rest': false,
          'notes': [
            [4, octave, 1, '#', 'start'],
            [6, octave, 0, '', ''],
          ],
        },
      ],
  ];
  return {
    'id': id,
    'title': 'Song',
    'engine': 'muscriptor',
    'separated': true,
    'separation': 'instruments',
    'detected': [
      {'id': 'acoustic_piano', 'name': 'Piano', 'share': 0.81},
      {'id': 'drums', 'name': 'Drums', 'share': 0.6},
    ],
    'simplify': true,
    'history': {
      'current': 1,
      'versions': [
        {
          'id': 1,
          'step': 'transcription',
          'created': 1764600000.0,
          'parent': null,
          'notes': {'piano': 300, 'bass': 120},
          'changed': {},
        },
      ],
    },
    'timing': {'bpm': 120, 'beatsPerBar': 4, 'lead': 0.5, 'steady': true},
    'key': 'D minor',
    'parts': [
      {
        'id': 'piano',
        'name': 'Piano',
        'notes': 300,
        'included': true,
        'original': '/files/$id/piano.wav',
        'program': 0,
        'play': [
          [0.0, 0.5, 72],
          [1.0, 2.0, 76],
        ],
      },
      {
        'id': 'bass',
        'name': 'Bass',
        'notes': 90,
        'included': true,
        'original': null,
        'program': 33,
        'play': [
          [0.0, 0.5, 40],
        ],
      },
      {
        'id': 'vocals',
        'name': 'Vocals',
        'notes': 40,
        'included': false,
        'original': '/files/$id/vocals.wav',
        'program': 73,
        'play': null,
      },
    ],
    'skipped': [
      {
        'id': 'guitar',
        'name': 'Guitar',
        'reason': 'nearly silent',
        'original': '/files/$id/guitar.wav',
      },
    ],
    'mix': '/files/$id/mix.wav',
    'drums': '/files/$id/drums.wav',
    'score': {
      'sharps': -1,
      'beatsPerBar': 4,
      'bars': bars,
      'staves': [
        {
          'part': 'piano',
          'name': 'Piano RH',
          'abbrev': 'Pno. RH',
          'clef': 'treble',
          'measures': measures(5),
        },
        {
          'part': 'piano',
          'name': 'Piano LH',
          'abbrev': 'Pno. LH',
          'clef': 'bass',
          'measures': measures(3),
        },
        {
          'part': 'bass',
          'name': 'Bass',
          'abbrev': 'Bass',
          'clef': 'bass8vb',
          'measures': measures(2),
        },
      ],
      'groups': [
        {
          'part': 'piano',
          'staves': [0, 1],
        },
        {
          'part': 'bass',
          'staves': [2],
        },
      ],
    },
    'midi': '/files/$id/score.mid?v=2',
    'musicxml': '/files/$id/score.musicxml?v=2',
  };
}
