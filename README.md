# Smart Charts — blue, single-page version

Upload a CSV/TSV and the chart opens immediately. Search, category selection,
X/Y selection, group filters and the median switch are directly below it.
There is no header review, data preview, separate filters screen or sort control.
Categories stay in file order. Existing multi-line charts, tooltips and zoom remain.

## Use in your existing Flutter project

1. Back up your current project.
2. Replace its `lib` folder with this ZIP's `lib` folder (replace, not merge).
3. Copy `pubspec.yaml`, `test`, and `sample_data` into the project.
4. Run `flutter pub get`, `flutter analyze`, `flutter test`, then `flutter run`.
5. Do a full restart, not just a hot reload.

This ZIP contains source code, like the original ZIP. If starting in a new folder,
run `flutter create --project-name smart_charts .` first to generate platform
folders, then copy this ZIP's files into it. Requires Dart 3.10 or later and a
compatible Flutter SDK. No new runtime dependencies were added.

## How the code works

- `main.dart`: starts Riverpod and sets the blue theme.
- `ui/home_screen.dart`: picks the file, displays loading/errors, calls
  `compute(UploadDataSet, request)` and loads the returned dataset into Riverpod.
- `core/data_engine.dart`: reads CSV/TSV, detects a header, identifies numeric
  columns, chooses initial grouping filters and prepares chart values.
- `state/chart_state.dart`: stores selections. Upload selects the recommended X
  column, all numeric Y columns and all categories. Repeated categories start
  with the first grouping value in file order; no state names are hardcoded.
- `ui/chart_controls.dart`: search and controls on the same page. Search text is
  local widget state; changing selections updates the shared Riverpod state.
- `ui/chart_view.dart`: draws the chart, median lines, tooltips and zoom controls.
- `ui/chart_viewport.dart`: compatibility placeholder from the old renderer.

Search narrows the checkbox list. Tick individual categories, or press **Show
only results** to display all matches. **Select all** restores all categories.
An initial group such as Area is displayed above the chart and in its dropdown.
**Reset selections** returns to the automatic Upload defaults.

## Performance

Parsing runs in a background isolate on mobile/desktop via Flutter's `compute`.
On web, `compute` runs on the current event loop. Unique column values are cached
per dataset, category checkboxes are built lazily, and typing in search does not
recalculate the chart. The existing file limits remain: 5 MB, 20,000 data rows,
100 columns. Chart cost still grows with the number of selected points/lines.

## Data limits

CSV/TSV only, UTF-8, dot-decimal numeric values. Automatic header detection is a
heuristic: conventional text headings above numeric rows work; unusual/multi-row
headers may need cleaning in the source file. Headerless data is retained when
no header is detected. This is not a universal Uploader for every table layout.

All selected lines share a Y scale; deselect measurements with incompatible
units. Repeated categories are never summed or averaged silently. If categorical
filters cannot distinguish duplicate rows, the chart explains the problem.
Selecting All values can reintroduce that duplicate-category message. Missing
numbers remain gaps. Categories use equal spacing, including dates/numeric X.

## Verification for this update

Dart formatting/syntax parsing and local Upload-path checks passed. Regression
tests are included for direct Upload, initial grouping, multiple lines, search,
missing values and zoom. Flutter analysis and runtime tests could not run here:
automatic approval review blocked Flutter startup when it attempted access to
the environment metadata endpoint. Run `flutter analyze` and `flutter test` on
your computer, then try the bundled forest CSV before your demo.
