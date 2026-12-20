# Contributing to LLM Config for Dart

## Development

Use a stable Dart 3 SDK. Run `dart pub get` in each [package](packages/) or [example app](examples/) you change. The [presets override](packages/llm_config_presets/pubspec_overrides.yaml) points to the local core package.

## Testing

Run these checks from the same directory. For example apps, replace `example` with `bin`.

```sh
dart format --output=none --set-exit-if-changed lib example test
dart analyze --fatal-infos
dart test
```

For a package, also run `dart run --enable-asserts example/main.dart`. For an app, follow the [notes assistant](examples/notes_assistant/README.md#run) or [code review CLI](examples/code_review_cli/README.md#run) instructions. See [CI](.github/workflows/ci.yml) for the full checks.

### Flutter integration

[Flutter CI](.github/workflows/flutter.yml) tests both local packages with stable Flutter on the VM and in Chrome. The [test project](tool/flutter_smoke/) checks locale changes, saved selections and JSON version handling. From the repository root, run the following commands.

```sh
cd tool/flutter_smoke
flutter pub get
dart format --output=none --set-exit-if-changed test
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub --platform chrome
```

### Line coverage

Use stable Dart and resolve dependencies in both package directories first. From the repository root, run the following commands in a shell that supports subshells.

```sh
(cd packages/llm_config && dart test --coverage-path=coverage/lcov.info)
(cd packages/llm_config_presets && dart test --coverage-path=coverage/lcov.info)
dart tool/coverage.dart
```

The [coverage workflow](.github/workflows/coverage.yml) summarizes the Dart VM results and saves both LCOV files as the `dart-lcov` artifact. The combined percentage divides the total lines hit by all executable lines reported under the two packages' `lib/` directories. It excludes the example apps, Flutter tests and Chrome runs.

On pushes to `main`, a separate job records the percentage in the `dart-line-coverage` GitHub check. The README badge reads that check from the public GitHub API. Pull requests only collect and report coverage in Actions.

## Guidelines

- Keep the core SDK-independent and free of runtime dependencies. Use public imports and fictional data in examples and tests.
- Add regression tests for behavior changes. Preserve explicit selections, error codes, field paths and [version 1 JSON compatibility](packages/llm_config/test/fixtures/schema_v1/).
- For preset changes, verify the region, URL, protocol and model IDs against official sources. Update the source links, check date, [catalog](packages/llm_config_presets/README.md#catalog), [Chinese guide](docs/guide.zh-CN.md#内置服务列表) and tests. Keep preset IDs and saved connections stable.

## Pull requests

Describe the change, compatibility impact and checks you ran. Document public APIs in English and update the affected package README and changelog.

---

[Report a security issue privately](SECURITY.md) · [License](LICENSE)
