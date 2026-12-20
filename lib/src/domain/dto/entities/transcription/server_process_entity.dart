import 'server_process_phase_enum.dart';

class ServerProcessEntity {
  final ServerProcessPhaseEnum phase;

  final int? exitCode;

  /// The last lines printed, kept to explain [ServerProcessPhaseEnum.exited].
  final List<String> log;

  const ServerProcessEntity({
    required this.phase,
    this.exitCode,
    this.log = const [],
  });
}
