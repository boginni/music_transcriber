# CLAUDE.md

Rules for changing code in this repository. Architecture and setup: `README.md` (app) and `server/README.md` (server). Goals and scope: `docs/vision.md`; read it before proposing features, and ask before crossing its out-of-scope list.

## Project

Music Transcriber turns a recording into sheet music you can play back, check by ear and clean up. All the AI runs locally on the user's NVIDIA GPU. It has two parts:
- **The Flutter app** (repo root): Clean Architecture (`domain` / `external` / `ui`) plus a Dart workspace in `packages/`. Built and tested only on Linux desktop.
- **`server/`**: a Python FastAPI server (uv) that runs the models (SAM Audio, Demucs, PE-A-Frame, MuScriptor) and turns notes into a score.

Domain vocabulary is **English**, with music terms (`part`, `clip`, `staff`, `bar`, `isolator`, `stem`); name new identifiers in the language of their neighbours.

## Existing code is the standard, read with context

The hand-written base (`ui/app`, `ui/shell`, `ui/home`, `ui/history`, `ui/splash`, `domain`, `external` outside transcription/lab, and `packages/`) is the reference. **`ui/transcribe`, `ui/lab` and their domain/external counterparts, and most of `server/`, were grown quickly during a proof of concept and are due for refactoring: don't copy their patterns** (mutable controllers, large pages, doc comments everywhere, prefixed l10n keys).
- When a pattern conflicts with these rules or doesn't fit the need, point it out instead of quietly repeating or diverging from it.
- **Making later refactoring easy is the goal.** When it's unclear how something will scale, build it to come apart easily: small pieces, constructor-injected dependencies, nothing tangled with other features.
- Don't start unrequested refactors. Suggest them and let the user decide.

## Commands

```bash
# App
flutter pub get
flutter analyze
flutter test                      # 3 known failures: the old template goldens (shorten_url_list_tile, home_page)
flutter run -d linux --dart-define-from-file=.env
cd packages/app_l10n && flutter gen-l10n

# Server
cd server && uv run uvicorn transcriber.api:app --port 8765
cd server && uv run pytest -q -p no:warnings   # no GPU needed
cd server && uvx ruff check transcriber tests  # --fix for import order

# App server (relay, LLM review, notifications)
cd server/music_transcriber_server && uv run pytest -q -p no:warnings
cd server/music_transcriber_server && uvx ruff check .
```

Verify with `dart analyze` (`flutter analyze` leaves out `architecture_lints`) and the tests; say when a change isn't exercised by tests. Run the Python tests and ruff for every server change.

## Layer rules (non-negotiable)

- `ui` imports only `domain` and workspace packages, never `external/`. Sole exception: `ui/app/app_dependencies.dart` (composition root).
- `domain` never imports `external/` or `ui/`.
- `external` implements domain contracts and is the only layer touching SDKs and I/O (Dio, file system, `Process`/PipeWire, clipboard…). Static/singleton SDK calls go behind a class.
- Constructor parameters are interface types, never `*Impl`.

## Platform

- Linux desktop is the only target for now (see `docs/vision.md`). `dart:io` and platform-specific code are allowed **only inside `external/` datasources**; platform checks and `dart:io` types never leak into `domain` or `ui`.

## Workspace packages (`packages/`)

Each package is built to be **exported to another project as is**.

| Package | Holds | Depends on |
| --- | --- | --- |
| `app_l10n` | Strings (`.arb`) and `context.l10n` | — |
| `app_assets` | Images, fonts and other assets | — |
| `app_design_system` | Design-system widgets | `app_assets` |

`error_handler_with_result` (`Result<T>`, the `Failure` hierarchy) and `custom_go_router` (typed routes over `go_router`) come from `../feature_support_lib/packages/`, by path, shared with other projects. Don't change them from here: that repository has its own `CLAUDE.md`.

- A package never imports the app (`package:music_transcriber/...`) or another package's `lib/src`. Edges only along the table; keep the graph shallow and acyclic and justify new edges.
- Each package is complete: own `pubspec.yaml` (`resolution: workspace`), `README.md`, `CHANGELOG.md`, barrel file `lib/<package>.dart`, and code generation run from inside it. Several packages still lack a `CHANGELOG.md`; add one when touching them.
- Reusable-outside-the-app things (strings, assets, generic widgets, infrastructure) belong in packages; app business logic stays in `lib/`.
- Use the packages: UI text goes in **both** `packages/app_l10n/lib/src/l10n/intl_en.arb` and `intl_pt.arb` via `context.l10n.<key>` (no hard-coded strings); assets go in `app_assets`, not the app `pubspec.yaml`; prefer design-system components and theme values over inline ones.
- **Strings (l10n):**
  - Name each key after its English text, written out literally in snake_case (`url_cannot_be_empty`, `sent_url_is_invalid`). "Could not load saved scores" → `could_not_load_saved_scores`, not `library_load_error`. Prefixed keys such as `lab_*`, `engine_label` or `delete_score_title` are legacy; never copy them.
  - Use `x`, `y`, `z`, `w` for variables, in that order, both in the key and in the placeholder: "Bar {x}" → `bar_x`; "{x} of {y} notes" → `x_of_y_notes`.
  - For long texts, keep the key literal but shorten it: keep the words that identify the text and drop filler. Add a suffix such as `_title` or `_message` only when the same text needs two keys.
  - **Automate it:** the agent may move any hard-coded UI string in its own diff into both `.arb` files and run `flutter gen-l10n` without asking.
- Don't extract new packages unasked. Suggest it when it clearly fits.

### Shared library (`../music_lib`)

`sheet_music` (the score model, engraving and `ScoreView`) and `music_synth` (SoundFont and simple synths, the instrument list, `MixTrackEntity` and `mixPcm`, the mixer widgets, `PcmPlayer`) live in `../music_lib`, a separate repo shared with `vaibe_piano` and `violin_app`, and are path dependencies here. The app supplies the SoundFont (`app_assets`) to `SoundFontSynth`. `media_playback_components` (`TransportWidget`, `WaveformPainter`, the preview player) and `media_file_picker` come from there too.
- The audio file dialog is `CustomFilePicker` from `../feature_support_lib`, with a play button under each recording (`MediaFilePickerPlugin`). `.m4a` files can be picked but not previewed: SoLoud doesn't decode them.
- **Change it there, never by copying it into this repo.** Follow `../music_lib/CLAUDE.md`; it says how to check the other apps after an API change.
- Music code that another app will use (note naming next) moves there when a second app needs it. Suggest it; don't move it unasked.

## Required patterns

### Repository chain
```
domain/repositories/x_repository.dart       abstract interface class XRepository { Future<Result<T>> ... }
external/datasources/x_datasource.dart      class XDatasource { Future<T> ... }   // throws
external/repositories/x_repository_impl.dart  try { return Result.success(await datasource.m()); } catch (e, s) { return Result.failureFromCatch(e, s); }
```
- Entities and params live in `domain/dto/entities` and `domain/dto/params`; JSON parsing lives in `external/dto/models` (`XModel` → `XEntity`).
- **Datasources are the backend:** all I/O (HTTP to the server, files, audio output, SDKs) happens there and nowhere else.
- **Repositories own business logic and composition** and may combine many datasources into one object (`AudioRepositoryImpl`).
- When a controller combines several repositories to build one thing, weigh (case by case) a single repository returning the finished object.
- New failures extend `Failure` and set `isFatal`: domain ones in `domain/`, HTTP ones in `external/architecture/` (`data_failures.dart`).

### UI feature
Layout per feature: `ui/<feature>/<feature>_route.dart`, `controllers/`, `pages/`, `components/` (reference: `ui/history`, `ui/home`).
- A page with several screens has `XStore extends ChangeNotifier implements ValueListenable<XStoreState>`, with a **sealed** `XStoreState` and a factory constructor per state (`ShortenHistoryStore`, `ProjectsStore`).
- **A state is a screen, not a variant** (the Cubit pattern, without the package). Each state is one distinct thing the page shows, paired with its own component (`shorten_history_<state>_component.dart`): `initial`, `loading`, `empty`, `success`, `failure`. A route opened without a valid id is a `failure` (`InvalidRouteParamsFailure`), and what a page shows in several ways once loaded is a nested sealed class under `success` (`detecting` and `busy` in `AnalysisStore`, which show the task progress and the server-busy screen). Data lives only in the state where it exists (`success(List<X> items)`), so nothing is `late` or nullable waiting for a load: "project is null" can't happen. Never split one screen into several states that build the same component with small changes (`successSaving`, `editing`, `loadingMore`): that difference is data inside the state (`cancelling`, a mode enum) or a nested store. Two states that build the same component are one state.
- **A store with states always starts in `initial`** (`XStoreState _state = XStoreState.initial();`), the page before the controller has acted: an idle form, or a blank frame (`const Offstage()`) on a page that loads on open. Only the controller moves it on (`init()` → `loading` → `success` / `empty` / `failure`).
- **Plain fields sit next to the states** (MobX-style observable fields with `notifyListeners`, without the package) for what exists whatever the state is: the selected tab, a filter, form controllers (`InstrumentsStore.filter`). A value that only exists once loaded goes in its state instead. A page or widget with a single screen has fields only, no sealed state, and notifies once per change (`ServerStatusStore`, `AppStore`; `ScoreViewStore` and `ScorePlaybackStore` in `sheet_music`): don't invent `initial` / `success` just to have a pair, and don't wrap one set of fields in a single-state class; add the sealed state when a second screen appears. A page with nothing to keep has no store (`SplashPage`).
- **Constructors run no logic**, in any class (stores, controllers, routes, repositories, datasources, widgets, states): they only assign fields and create the objects the class owns in field initializers (a store's `TextEditingController`). No loading, I/O, subscriptions, listeners, `init()` calls, computation or branching (not even a `??` default computed from another argument); that starts in an explicit method (`controller.init()`, called by the page after the first frame). To rebuild on a store's text controller, listen to it where it's shown (`Listenable.merge([store, store.filter])`), not from the store's constructor. JSON parsing factories (`XModel.fromJson`) are parsing, not construction, and stay.
- **The store holds all state** that affects what the user sees or submits: data, form values, tabs, toggles, the selected clip, and any controller (`TextEditingController`, `ScrollController`, `AnimationController`, `FocusNode`…) needed to restore the widget as the user left it. The store creates and disposes those controllers (`HomeStore.urlController`); pages, components and dialogs keep no variables of their own, so any widget can be shown in any state by injecting a store. Judge by effect, not by type: a text controller holds the user's input, so it is never "plumbing".
- **A small widget may keep a controller that only animates what the store already says.** A button's expand `AnimationController` can live in the button, as long as `isExpanded` is in the store.
- **Per-item state goes in nested stores.** A page store (or its success state) holds one small store per item, each with its own fields (`isExpanded`, a note being typed) and its controllers too when that matters (`LabCutNotesStore` per lab cut).
- When unsure, ask.
- **Controllers are `const`, stateless plain classes** (`HomeController`): only `final` injected dependencies (repositories positional, stores as `required` named, child controllers). No mutable fields, `late`, caches, flags, timers or subscriptions. They set the store's state and fields and nothing else UI-related.
- On failure: `store.state = XStoreState.failure(result.failure); result.failure.throwError();`. Never swallow errors; the global handler reports them.
- `XPage` is a `StatefulWidget` that calls `controller.init()` in a post-frame callback, then switches exhaustively over the state (`ValueListenableBuilder` / `ListenableBuilder`): one component per state, one state per component.
- Widgets for one feature go in its `components/`; design-system ones in `packages/app_design_system`.
- Naming: `XComponent` is a page section owned by that page (`HomeHeaderComponent`); `XWidget` is a small reusable piece. Role suffixes `_dialog`, `_tile`, `_modal`, `_builder` stay.

### Routing
Every screen must open from a URL alone, like a web app.
- Inputs are primitives in path/query params. Never feed a screen objects via `extra`, constructors or globals. Detail screens take an **id** and load in their controller.
- `getRouteFromParams` rebuilds the full route from params only. Params are nullable and parsed leniently (`int.tryParse(params['id'] ?? '')`).
- **Expect missing or invalid params.** `hasValidParams` is never called by the router, so every screen that takes params must cope: the controller sets a failure state with `InvalidRouteParamsFailure`, and the page gives it its own text.
- Each feature has `XRouteConfig extends AppRouteConfig` (static `basePath`, `hasValidParams`, `getRouteFromParams`) and `XRoute extends AppRoute` (`toPath`, `toScreen`), registered in `ui/app/app_routes.dart`. The route builds the stores and controllers (`ShellRoute`, `HistoryRoute`).
- Navigate with typed routes (`context.goToRoute(XRoute(...))`, `context.pushRoute(...)`), never raw paths.

### Dependency injection
- Register datasources and repositories in `AppDependencies._registerAll` as `registerFactory<Interface>(() => Impl(i.get(), ...))`. Never controllers or stores (except app-wide `AppStore`); routes build those.
- Debug/mock variants are chosen at registration by an `EnvironmentSettings` flag, never `if (mock)` inside production classes.
- **Scoped containers:** a route group can own a `GetIt.asNewInstance()` container (`ui/shell/shell_dependencies.dart`) for things shared only within it. New contexts with shared state get `<context>_dependencies.dart` next to their routes file.
- **Locator-resolved dependencies are positional, interface-typed params** in every layer: `ShortenUrlRepositoryImpl(i.get())`, `HomeController(AppDependencies.get(), AppDependencies.get(), store: store, ...)`. Everything the caller builds or chooses (stores, child controllers, `appController`, route params) is `required` named.
- **Only routes use a service locator.** Exceptions: the containers' own registration and bootstrap in `main.dart`. Deeper dependencies are passed through constructors from the route.

### Configuration
- Compile-time only, via `EnvironmentSettings` (`String/bool.fromEnvironment`) fed by `--dart-define-from-file=.env`. New keys go in `.env` and `example.env`. The server URL is `TRANSCRIBER_URL`.

### Tests
- Mirror `lib/` under `test/src/`. Name tests `given ... when ... then ...` (Dart) and `test_given_..._then_...` (Python).
- Widget tests inject fake repositories and stores; no real server or GPU. Server tests use fakes for the models (`server/tests/`).
- Visual checks may render scratch goldens outside the repo; don't commit new goldens unasked.

## Server (`server/`)

Layers, outside in; each calls only the ones below it (`server/README.md` has the table):
- `api.py`: HTTP only — form fields in, status codes out, no logic.
- `service.py` (and `lab.py`'s service): the use cases.
- `jobs.py`, `projects.py`, `history.py`: typed state and the folders on disk.
- `audio/` (models and DSP), `notation/` (notes → staves → JSON/MusicXML/MIDI), `sheet.py` (job → JSON the app parses).
- GPU work runs under `gpu_lock` and reports through `progress`; models load through `models.use(...)` so they can be unloaded when idle.
- Style: ruff (`E F W I B UP`, line length 100), typed dataclasses over dicts, small functions. New dependencies go through `uv add`, never pip.
- API changes are contract changes: update the app's datasource, model and tests in the same change.

## Code style

- Follow `analysis_options.yaml` (relative imports, single quotes, trailing commas, `prefer_final_locals`, `unawaited_futures`, no `print`).
- **No comments**, except `// BUG:`, `// TODO:` and `// REFACTOR:`, nor Python docstrings, and `///` before a declaration for something truly non-obvious (a model quirk, a measured threshold, a workaround).
- `dart analyze` also runs `architecture_lints` (`../feature_support_lib`, its README lists every rule): new code follows them.
- Enum types end with `Enum` and live in a file named after them: `NoteNamingEnum` in `note_naming_enum.dart`. Generated code is exempt.
- Small single-purpose classes; split rather than grow. Prefer `const` constructors and immutable state.

## Coupling and duplication

A guide, not a rule: don't duplicate or extract by reflex. Validated code (a page, a datasource, a feature folder) should be liftable and copyable with little untangling.
- **Duplicate rather than tie together.** When two segments need the same few lines, copying is often better than a shared helper both now depend on.
- **Extract only with a real purpose:** a meaningful named operation, hidden complexity, or a true single point of change.
- **No webs of calls:** no features reaching into each other's controllers, stores or components. Dependencies flow one way, through constructors. Copy, or point out that it belongs in a shared place.
- **Share what must have one source of truth** (domain contracts, `Result`/`Failure`, routing, design system, the server's JSON formats) in a domain contract or a package, never via a helper borrowed from another feature.

## Music, models and measurements

- **Measure before keeping.** A change to isolation, transcription or cleanup is a guess until it's tested on the reference cases (`docs/tuning-ideas.md`). The ear-verified violin parts of *Reanimate* and *VACANT INTERFERENCE* must never get worse.
- Keep the three questions separate: what the isolator is told to look for, what instrument is really there, and how it's written and played.
- Nothing destructive: derived audio keeps its source, note edits are versions.

## Don't touch without asking

- `.env`, model weights and caches (`~/.cache/huggingface`, `server/models/`).
- `server/output/`: the user's recordings, jobs and lab experiments. Copyrighted audio never enters git or leaves the machine.
- Version in `pubspec.yaml` and `server/pyproject.toml`.
- `docs/vision.md` scope decisions.

## Git

- Branches: `main`, `dev` (work happens on `dev`).
- **Commit only when the current request asks for it.**
