# Code review CLI

English · [简体中文](README.zh-CN.md) · [Project home](../../README.md)

The same review task uses a company gateway by default and a local model for `private-demo`. This pure Dart example reads a JSON file and prints the selected connection and API model ID. It never reads repository source, retrieves secrets or calls a model.

The app uses [llm_config](../../packages/llm_config/README.md) alone. Both connections are configured by hand.

## Run

From the repository root with Dart 3, run the review task once with the default and once with a repository name.

```sh
cd examples/code_review_cli
dart pub get
dart run bin/main.dart config/example.json code.review
dart run bin/main.dart config/example.json code.review private-demo
```

The two commands print the following targets, in order.

```text
code.review → company / demo/Code-V2.1
code.review → local / demo-code:7b
```

## Choose a task

The [entry point](bin/main.dart) accepts a configuration file, a purpose and an optional repository name. Omit the name to use the purpose default. A supplied name must match a saved selection.

| Purpose | Default connection | With `private-demo` |
| --- | --- | --- |
| `code.review` | `company` | `local` |
| `code.commit_message` | `local` | `local` |
| `code.explain` | `local` | `local` |
| `code.generate_tests` | `company` | `local` |

## Read the configuration

The [sample file](config/example.json) is a UTF-8 JSON object with two required fields.

- `registry` holds the version 1 registry. The company gateway uses the custom protocol `company-review-v2` and the full path `/teams/dev/v2`. The local server uses `local-code` without a credential reference. Both models have the local ID `coder`.
- `repositories` holds the app's explicit selections. Use `{}` when there are none. In the sample, this field has the following value.

```json
{
  "private-demo": { "providerId": "local", "localId": "coder" }
}
```

The CLI checks the entire file before returning a result. This is the CLI's policy. The core also supports [checking a single selection on demand](../notes_assistant/README.md).

1. `decodeConfigJson` checks the original text for syntax errors and duplicate keys. An already decoded map can lose duplicates.
2. [The resolver](lib/code_review_cli.dart) restores the registry with `ModelRegistry.fromJson`. Then `validate()` checks all declarations and defaults.
3. `modelRefFromJson` and `resolve()` check each repository selection. A broken entry stops the command even when the requested repository is valid.

## Try an unknown repository

Run this command from `examples/code_review_cli`. It intentionally fails without editing the sample file.

```sh
dart run bin/main.dart config/example.json code.review unknown-demo
```

The CLI writes `unknownRepository at repositories` to standard error, leaves standard output empty and exits with code `1`. A misspelled repository cannot silently select the company gateway.

## Exit codes and diagnostics

| Exit code | Meaning | Output |
| --- | --- | --- |
| `0` | Target resolved | Purpose, connection ID and API model ID on standard output |
| `1` | Unreadable file, invalid JSON, configuration error or invalid repository choice | Read error or first diagnostic on standard error |
| `64` | Missing or extra arguments, or unsupported purpose | Usage and supported purposes on standard error |

Registry paths such as `providers[0].baseUrl` are relative to `registry`. Repository paths use zero-based file order. If the first repository names a model missing from its connection, the CLI reports `modelNotFound at repositories[0]`. A duplicate key reports `duplicateJsonKey` at the second opening quote. Diagnostics omit the raw JSON, endpoints and credential references.

## Verify

Run the [tests](test/code_review_cli_test.dart) and checks from `examples/code_review_cli`. The tests check the resolved fields and launch the CLI to verify its output and exit codes.

```sh
dart format --output=none --set-exit-if-changed bin lib test
dart analyze
dart test
```
