import 'package:flutter_test/flutter_test.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/part_request_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/recording_entity.dart';
import 'package:music_transcriber/src/domain/dto/entities/transcription/separation_mode_enum.dart';
import 'package:music_transcriber/src/ui/transcription_setup/transcription_setup_route.dart';

void main() {
  Map<String, String> paramsOf(String path) {
    final uri = Uri.parse(path);
    return {'projectId': uri.pathSegments[1], ...uri.queryParameters};
  }

  test(
    'given own parts '
    'when the setup link is followed '
    'then they come back from the URL alone',
    () {
      const guitar = PartRequestEntity(
        id: 'rhythm_guitar',
        name: 'Rhythm guitar',
        prompt: 'the guitar on the left, "crunchy"',
        label: 'distorted_electric_guitar',
      );
      final route = TranscriptionSetupRoute(
        projectId: 'p1',
        range: const ClipEntity(
          start: Duration.zero,
          end: Duration(seconds: 5),
        ),
        separation: SeparationModeEnum.instruments,
        instrumentIds: const ['violin', 'rhythm_guitar'],
        ownParts: const [guitar],
      );

      final back =
          TranscriptionSetupRouteConfig().getRouteFromParams(
                paramsOf(route.toPath()),
              )
              as TranscriptionSetupRoute;

      expect(back.instrumentIds, ['violin', 'rhythm_guitar']);
      final [part] = back.ownParts;
      expect(
        (part.id, part.name, part.prompt, part.label),
        (
          guitar.id,
          guitar.name,
          guitar.prompt,
          guitar.label,
        ),
      );
    },
  );

  test(
    'given a broken parts parameter '
    'when the link is followed '
    'then it opens without own parts',
    () {
      for (final parts in ['{nope', '{"id": 1}', '[{"id": "x"}]']) {
        final route =
            TranscriptionSetupRouteConfig().getRouteFromParams({
                  'projectId': 'p1',
                  'separation': 'instruments',
                  'parts': parts,
                })
                as TranscriptionSetupRoute;

        expect(route.ownParts, isEmpty, reason: parts);
      }
    },
  );

  test(
    'given a name '
    'when an id is made for it '
    'then it is snake_case and not taken',
    () {
      expect(PartRequestEntity.idFor('Guitar 2!', const []), 'guitar_2');
      expect(PartRequestEntity.idFor('Violin', const ['violin']), 'violin_2');
      expect(PartRequestEntity.idFor('  ', const ['part']), 'part_2');
    },
  );
}
