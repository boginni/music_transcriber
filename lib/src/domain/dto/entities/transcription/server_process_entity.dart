enum ServerProcessPhase { stopped, starting, running, stopping, exited }

class ServerProcessEntity {
  final ServerProcessPhase phase;

  final int? exitCode;

  // The last lines it printed, kept to explain an unexpected exit.
  final List<String> log;

  const ServerProcessEntity({
    required this.phase,
    this.exitCode,
    this.log = const [],
  });
}
