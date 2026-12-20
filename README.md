# dotcsv Module Tests

<p align="center"><img src=".github/readme/card.png" width="100%" alt="CSV module tests for Blazium Engine"></p>

**CSV:** Read, write, index and stream CSV and other delimited files, with dialects, typed rows and async tasks.

Main classes: `CSV`, `CSVReader`, `CSVWriter`, `CSVTable`, `DSVImporter`.

## Watch it run

<a href="https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-dotcsv-walkthrough.mp4"><img src=".github/readme/results.png" width="100%" alt="The CSV tests running on Blazium 0.9.83"></a>

Recorded on 2026-12-19 with the released Blazium 0.9.83 editor for Windows (Godot 4.8 line): **41 tests, 293 checks, none failing.** [Watch the walkthrough](https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-dotcsv-walkthrough.mp4) (27 s). It shows the test files, the code of one test and the real run, with nothing typed by hand.

Run the same tests yourself from this folder. The [Blazium CLI](https://blazium.app/download/cli) downloads the exact editor version and gives you its path, so you test on the same build as the recording:

```bash
blazium-cli install 0.9.83
"$(blazium-cli editors path 0.9.83)" --headless --path . -s run_tests.gd
```

In PowerShell:

```powershell
blazium-cli install 0.9.83
& (blazium-cli editors path 0.9.83) --headless --path . -s run_tests.gd
```

To try another build, install it by version number (`blazium-cli install <version>`) and pass that number to `editors path`. `blazium-cli editors` lists what you have installed.

Read more: [CSV on the Blazium blog](https://blazium.app/news/dotcsv-module).

A standalone Blazium project for validating the native `dotcsv` module.

This project mirrors the other Blazium module test projects. It uses the native `Autowork` test runner and exercises the script-facing API exposed by `CSV`, `DSVImporter`, `DSVExporter`, `CSVImporter`, and `CSVExporter`.

## Requirements

- A Blazium editor build that includes the `dotcsv` and `autowork` modules.
- The Blazium executable on your `PATH`, or a direct path to the executable.

These tests were created against the Blazium `csv-module` branch after adding `modules/dotcsv`.

## Running Tests

From this project directory:

```bash
blazium --headless -s run_tests.gd
```

On Windows with a local source checkout:

```powershell
path/to/blazium/bin/blazium.windows.editor.x86_64.console.exe --headless -s run_tests.gd
```

The process exits with the Autowork failure count. A successful run exits with `0`.

## Coverage

The suite validates:

- `DSVImporter`: quoted fields, escaped quotes, embedded line endings, invalid delimiters, and uneven row handling.
- `DSVExporter`: CRLF output, quote and delimiter escaping, row padding, and file export.
- `CSVImporter`: typed field conversion, headers, column type unification, disabled unification, colors, vectors, arrays, and dictionaries.
- `CSVExporter`: typed rows, dictionaries with dynamic headers, hex color output, packed color arrays, and round-trip behavior.
- `CSV`: property access, `load_string`, `load_file`, `save_to_string`, header mode, and indexed row mode.
- `ResourceImporterCSV`: editor-class availability when the running build exposes editor classes.

## Troubleshooting

If `ClassDB.class_exists("CSV")` fails, rebuild Blazium with the `dotcsv` module enabled.

If `ClassDB.instantiate("Autowork")` fails, rebuild Blazium with the `autowork` module enabled.

If file-based tests fail, make sure the project is run from this directory so `res://` resolves to the test project.

## License

MIT License. See `LICENSE`.
