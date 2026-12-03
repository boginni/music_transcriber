## App Design System

Design-system widgets shared by the app. Widgets take their text as parameters, so the package has no dependency on the app's strings.

- Atoms: theme and image builders (`CustomFontBuilder`, `InverseBrightnessBuilder`, `RainbowThemeBuilder`, `PlaceHolderImage`, `FaviconWidget`).
- Molecules: `ConfirmDialog.show` (asks before a destructive action, returns `true` to go ahead) and `NameDialog.show` (asks for a name, `null` when cancelled).
- `LabeledDropdown<T>`: a label, a dropdown of values and a tooltip explaining the choice.
