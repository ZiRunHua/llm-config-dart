# Notes assistant

English · [简体中文](README.zh-CN.md) · [Project home](../../README.md)

A draft follows the app's translation default. A private diary stays on the device, even after a restart and a change of account. What happens when the user deletes the local model?

This pure Dart example uses [llm_config](../../packages/llm_config/README.md) and [llm_config_presets](../../packages/llm_config_presets/README.md). It resolves fictional model IDs offline. No API key, model server or Flutter installation is needed.

## Run

From the repository root with Dart 3, run the following commands.

```sh
cd examples/notes_assistant
dart pub get
dart run bin/main.dart
```

## Follow the two notes

The [demo](bin/main.dart) prints the initial defaults for four features. It then pins `diary` to the local model and simulates a restart in memory. The console uses Chinese labels. These two lines show the translation targets just after the default changes.

```text
draft / notes.translate → 工作账号 / demo/Chat-V1
diary / notes.translate → 本机 / demo-local:8b
```

| Action | Draft (`draft`) | Private diary (`diary`) |
| --- | --- | --- |
| Pin the diary to the device | Personal account | Device |
| Restore both documents and change the default | Work account | Device |
| Delete the local model | Work account | `modelNotFound at selected` |
| Explicitly clear the diary selection | Work account | Work account |

The error is intentional. The diary can use the new default only after the user clears its selection.

## How the app stores choices

[The initial registry](lib/sample_registry.dart) uses one DeepSeek template for two accounts and an Ollama template for the device. All three models share the display name `通用` and local ID `chat`. The connection ID distinguishes them.

| Connection ID | Default purposes |
| --- | --- |
| `personal` | `notes.translate`, `notes.polish` |
| `work` | `notes.summary` |
| `device` | `notes.extract_tags` |

[NotesAssistant](lib/notes_assistant.dart) applies a note's selection to every purpose for that note. `save()` returns two JSON strings. One holds the version 1 registry. The other records only the notes with an explicit selection.

```json
{
  "diary": { "providerId": "device", "localId": "chat" }
}
```

`restore()` decodes each document with `decodeConfigJson`. Changing a default creates a new registry and leaves the note selections intact.

## Check before deleting

1. `inspectModelImpact(ref)` finds the default for `notes.extract_tags`.
2. `notesUsing(ref)` finds `diary` in the app's own records.
3. After confirmation, `deleteModel(ref)` removes the model and the affected default. It keeps the diary's reference for repair.

Until the app assigns a new default for tag extraction, requesting tags for an unpinned note reports `purposeUnbound`.

## Diagnose a broken selection

- A missing record uses the default. For an existing record, `modelRefFromJson` rejects null or malformed data. Pass valid references to `resolve()` even if the target might have been deleted or disabled.
- A duplicate key stops restoration with `duplicateJsonKey`. The path identifies the document (`registry` or `notes`). The position points to the second occurrence.
- An invalid reference structure affects only that note during normal use. If the second record lacks `localId`, reading that note reports `invalidJson at selected.localId`. Both `save()` and `notesUsing(ref)` inspect all records and report `invalidJson at selections[1].localId`.

## Verify

Run the [tests](test/notes_assistant_test.dart) and checks from `examples/notes_assistant`.

```sh
dart format --output=none --set-exit-if-changed bin lib test
dart analyze
dart test
```

For an app that validates the entire configuration before each operation, see the [code review CLI](../code_review_cli/README.md).
