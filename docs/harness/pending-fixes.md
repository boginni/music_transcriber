# Pending harness fixes

## 0001-state-and-widget-variables

Done: CLAUDE.md (UI feature) now says the store holds every value and controller needed to restore what the user sees or submits, with the small-widget animation exception, nested per-item stores and "when unsure, ask". The instruments filter and own-part drafts, the lab focus node, new-experiment and add-descriptions forms, per-cut notes (`LabCutNotesStore`) and the sheet's step-setting value moved into their stores.

Left, with the question each one needs answered:
- `packages/app_design_system/lib/src/molecules/name_dialog.dart` keeps its `TextEditingController`. It is a package dialog shown from five places (pages and components) through `NameDialog.show`; moving the text out means every caller passes a controller from its store. Worth it, or is a self-contained "type a name" dialog an accepted exception?
- `ui/project/components/recording_clip_component.dart` keeps `_dragFrom`, the anchor of a waveform drag in progress. It is gesture plumbing, not something to restore, but the rule now says components keep no variables. Move it into `ProjectStore`, or accept it?
- `ui/home/pages/home_page.dart` (template reference) validates with `store.formKey.currentState.validate()` in the page, the pattern the proposal calls out. The controllers are already in `HomeStore`; validation should move to `HomeController`, which needs the l10n message handled differently (a failure or an enum the page maps to text).
- `ui/app/app_widget.dart` keeps an `AppLifecycleListener`, and `packages/custom_go_router/lib/src/route_wrapper.dart` keeps the built `AppRoute`. Both are app/router plumbing, not page state; left as they are.
- `packages/app_design_system/lib/src/atoms/rainbow_theme_builder.dart` owns a looping `AnimationController`; it animates nothing the user left, so it fits the small-widget exception.
- Stores holding controllers are disposed from `XController.dispose()` (called by the page), since routes have no lifecycle. If a route ever rebuilds its page without rebuilding the route, this would dispose a store still in use; a route-level dispose hook would be cleaner.
- `../music_lib/CLAUDE.md` still has the old "a view holds only plumbing" wording; it is its own project in this proposal and is fixed there, not here.

## 0002-store-states-and-constructors

Done: CLAUDE.md (UI feature) now says a state is a screen paired with its own component, data lives only in the state where it exists, stores with states start in `initial`, plain fields sit next to states (single-screen pages and widgets have fields only, and a page with nothing to keep has no store), and constructors run no logic in any class. In code:
- `AnalysisStore`, `ProjectStore`, `SheetStore`, `InstrumentsStore`, `LabStore`, `TranscriptionSetupStore` and `ServerProcessStore` start in a new `initial` state (rendered as `const Offstage()`); their controllers now move to `loading` themselves. `ProjectsPage` no longer shows the loading component for `initial`. `HomeStore`'s `success` is now `initial`.
- `ServerStatusStore` (offline/online built the same widgets) is a plain `status` field.
- `SplashStore` (one state) and `ShellStore` (states set by the page and never read) are gone, with the shell's 250 ms "success" timer.
- `InstrumentsStore` and `NewExperimentStore` no longer add listeners in their constructors; the instruments page and the new-experiment dialog listen to the text controllers where they're shown.
- `SheetStoreReadyState`'s constructor no longer computes its default selection; `SheetController` passes it.

Left, with the question each one needs answered:
- `PlayerStore` has `empty` and `loaded` states that build the same components (`PlayerBarComponent`, `ClipPreviewWidget`, `RecordingClipComponent`, `LabTransportComponent`); by the rule it is one screen and should be plain fields. It is also the `ScorePlayhead` the score follows, updated every frame, and its snapshot is passed into four components and three tests, so the change is large and touches playback timing. Do it as its own refactor?
- `SheetViewStore` wraps one set of view fields (zoom, panel, note names…) in a single immutable `SheetViewStoreState` with `copyWith`: a single-state class the rule forbids. Turning it into fields changes `SheetController._updateView` and every view setter. Do it with the player refactor?
- `HomeStore` (template reference) keeps `initial` / `loading` / `failure` as the proposal's known-gap fix says, but all three build `HomeHeaderComponent` with a flag, which the "two states that build the same component are one state" rule calls one screen (fields `isLoading`, `failure`). Which reading should the template follow?
- `ServerProcessStore`'s `starting` and `stopping` build the same spinner with a different label; kept as separate phases because `exited` carries data only it has. Merge them into one state with a phase enum?
- The new `initial` states render an inline `const Offstage()`, as the reference `HistoryPage` does, not a `*_initial_component.dart` per feature. Fine, or should each feature get the file?
- `../music_lib` (`ScoreViewStore`, `ScorePlaybackStore`) is its own project in this proposal and is fixed there.
