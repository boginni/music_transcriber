# architecture_lints: bringing in the new rules

Date: 2026-12-20. Lints from `../feature_support_lib/packages/architecture_lints`, as of
commit `8f8b434` plus the uncommitted changes in that repo at the time. Other sessions were
editing `feature_support_lib` and `music_lib` while this ran, so results may move.

## Result

- 14 new rules turned on in `analysis_options.yaml`: `repository_takes_no_functions`,
  `data_store_holds_state`, `factory_without_io`, `repository_methods_return_future`,
  `avoid_dart_io`, `avoid_nested_ternary`, `plain_collection_elements`,
  `avoid_map_entry_pattern`, `blank_line_around_collection_for`, `doc_comment_shape`,
  `max_two_plain_checks`, `avoid_negated_if`, `avoid_if_wrapping_if`,
  `assets_in_assets_package`.
- `dart analyze`: 139 issues before turning them on (from rules that changed), 390 just after,
  35 now. None of the 35 is an error or a warning.
- `flutter test`: 131 pass, 3 fail. They are the 3 known template goldens, the same 3 that
  fail on a clean `dev`.
- Nothing is committed.

## Changes that are more than renames

- **Repositories return Streams instead of taking callbacks** (`repository_takes_no_functions`,
  `repository_methods_return_future`):
  - `ServerRepository.watchStatus()` is now a `Stream<ServerStatusEntity?>`. The reconnect
    loop (null, wait 3 s, reconnect) is an `async*` in `ServerRepositoryImpl`.
    `ReconnectingStreamStore` is deleted.
  - `ServerProcessRepository.watch()` is now a `Stream`. `SubscriptionStore` is deleted.
  - Each subscription is now kept in the UI store (`ServerStatusStore.subscription`,
    `ServerProcessStore.subscription`), set and cancelled by the controller's
    `connect`/`disconnect`.
  - `AudioRepository.stop()` now returns `Future<Result<void>>`. `PlayerController` calls it
    with `unawaited(_stopPlaying())`, so `pause()` stays synchronous. The body of an async
    function runs synchronously up to its first `await`, so playback still stops at once.
- **Data stores only hold data** (`data_store_holds_state`):
  - `RunningServerStore` now has public fields (`changes`, `log`, `current`, `isStopping`).
  - The log trimming and the publishing (`_publishProcess`) moved into
    `ServerProcessDatasource`.
  - `ShortenUrlHistoryStore` is a plain list; the limit logic moved into
    `ShortenUrlDatasource`.
- **`avoid_dart_io`**:
  - `DeviceRuntimeDatasource.openExternally` now uses `UrlOpener` from `feature_url_opener`,
    a new path dependency. `url_launcher` was added to `linux/flutter/generated_plugin*`, so
    **the Linux app needs a full rebuild**. If nothing can open the link, it throws a new
    `NothingOpensUrlFailure` (not fatal).
  - `ServerDatasource.watchStatus` now uses `web_socket_channel` (new dependency, `^3.0.3`)
    instead of `dart:io`'s `WebSocket`.
- **l10n**: new key `https` (the URL field hint) in both `.arb` files; `gen-l10n` was run.
  CHANGELOG entries added to `app_l10n` and `app_design_system`.

Not covered by tests:
- the reconnect loop in `ServerRepositoryImpl.watchStatus`;
- the `web_socket_channel` switch;
- `UrlOpener`.

I didn't run the app. Worth a manual check: the GPU status shows "offline" and then comes back
when the server restarts, and "listen externally" from the sheet opens the browser.

## What's left (35) and why

| Count | Rule | Why it's left |
| --- | --- | --- |
| 18 | `name_what_it_is` | **Lint bug.** `set state(XState value)` is reported. The CHANGELOG says a setter's value is fine, and `checkParameter` receives `isOfSetter` but never uses it. |
| 11 | `name_what_it_is` | **Lint gap.** Parameters of redirecting factories such as `factory XState.busy({bool cancelling}) = XBusyState;` have to match the target's field-formal names (`this.cancelling`). The lint exempts constructor parameters for fields but misses redirecting factories, and it doesn't check fields. So the only fix is renaming the fields (`cancelling` → `isCancelling`, `running`, `playing`, `simplify`) across stores, pages and tests. I didn't, since that's a wide rename of PoC code that is due for refactoring anyway. Suggestion: exempt redirecting-factory parameters, or check bool *fields* too so it's consistent. |
| 2 | `avoid_dart_io` | `ServerProcessDatasource` and `RunningServerStore` need things `platform_io` doesn't offer: (1) the started process's **pid**, to signal the `setsid` process group (`kill -TERM -- -pid`), while `StartedProcessEntity` only has `kill()` on the single process; (2) the app's own `pid` for `TRANSCRIBER_PARENT_PID`; (3) a `workingDirectory` for `start` (`uv --directory` would work around that one). Suggestion: add `pid` to `StartedProcessEntity`, `workingDirectory` to `ProcessDatasource.start/run`, and `currentPid` to `HostPlatformDatasource`. |
| 2 | `avoid_one_letter_names` | `GetIt i` in `app_dependencies.dart`. The `i.get()` style is the one CLAUDE.md documents, and that file is already exempt from `max_lines` and `avoid_static_classes`. Suggestion: exempt it here too, or rename the convention (`locator`) in CLAUDE.md first. |
| 1 | `doc_comment_shape` | `packages/app_assets/lib/app_assets.dart` is generated (`/// GENERATED CODE - DO NOT MODIFY BY HAND`). Suggestion: skip files with a generated-code header. |
| 1 | `avoid_widget_methods` | The static `of(context)` on the `ThemeRegistryWidget` InheritedWidget. That's Flutter's own pattern, not a widget builder. Suggestion: exempt static `of`/`maybeOf` on an `InheritedWidget`. |

## Notes on the rules

- `max_two_plain_checks`: Dart promotes through the named locals, as the README says (checked
  with `isMissingParams`, `isValidRange` and `isIncomplete`), so splitting conditions cost no
  `!`.
- `name_what_it_is`: `uses…` and `keeps…` read as questions but aren't in `questionWords`. I
  renamed `usesCustomFont` → `shouldUseCustomFont` and `keepsPosition` →
  `shouldKeepPosition`. Consider adding `uses` and `keeps`.
- `avoid_hardcoded_text` reported `Text('https://')`, which has no words. I moved it to l10n
  anyway, but a URL scheme probably shouldn't count.
- `plain_collection_elements` together with `if (x case final y?)`: the usual way to promote a
  field inside a collection is now banned, so each one became `final y = this.y;` plus
  `if (y != null)`, or a null-aware element (`?_branchText(...)`, `'start': ?range?.start…`).
  That works, but it adds a local per optional element in many `build`s.
- `doc_comment_shape`: about 80 docs were rewritten, keeping what each one knew. The
  12-word summary with a `[reference]` sometimes forces an awkward reference. Server contract
  facts (band edges in Hz, the WAV layout, `[start, end]` seconds) have no good tag; I used
  `MEASURED:` or `QUIRK:`, which is a stretch. Consider a `CONTRACT:` (or `FORMAT:`) tag for
  data formats owned by another program.
- `avoid_map_entry_pattern` with `name_what_it_is`: `entry` is an empty noun, so every
  `.entries` loop now names its pair (`label`, `partCount`, `partChange`, `recording`). That
  reads well.

## Possible follow-ups (not done)

- Rename the bool state fields (`isCancelling`, `isRunning`, `isPlaying`, `shouldSimplify`)
  to clear the 11 factory-parameter reports. Better done as part of the planned
  `transcription`/`lab` refactor.
- Move `ServerProcessDatasource` to `platform_io` once it has `pid` and `workingDirectory`.
