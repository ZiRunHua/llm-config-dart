# LLM Config for Dart

[![Dart CI on main](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/ci.yml)
[![Flutter CI on main](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/flutter.yml/badge.svg?branch=main)](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/flutter.yml)
[![Dart VM line coverage for both packages](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapi.github.com%2Frepos%2FZiRunHua%2Fllm-config-dart%2Fcommits%2Fmain%2Fcheck-runs%3Fcheck_name%3Ddart-line-coverage%26per_page%3D1&query=%24.check_runs%5B0%5D.output.title&label=coverage&color=blue)](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/coverage.yml)
[![Dart SDK ^3.0.0](https://img.shields.io/badge/Dart-%5E3.0.0-0175C2?logo=dart&logoColor=white)](packages/llm_config/pubspec.yaml)
[![Flutter compatible](https://img.shields.io/badge/Flutter-compatible-02569B?logo=flutter&logoColor=white)](docs/guide.md#installation)
[![BSD-3-Clause license](https://img.shields.io/badge/License-BSD--3--Clause-357A38)](LICENSE)

A lightweight, SDK-agnostic LLM configuration management library for Dart and Flutter.

## Packages

| Package | Version | Pub Points | Description |
| --- | --- | --- | --- |
| [llm_config](packages/llm_config/README.md) | [![llm_config on pub.dev](https://img.shields.io/pub/v/llm_config?label=pub.dev)](https://pub.dev/packages/llm_config) | [![llm_config Pub Points](https://img.shields.io/pub/points/llm_config?label=Pub%20Points)](https://pub.dev/packages/llm_config/score) | Manages connections, models and feature defaults in pure Dart with no runtime dependencies. |
| [llm_config_presets](packages/llm_config_presets/README.md) | [![llm_config_presets on pub.dev](https://img.shields.io/pub/v/llm_config_presets?label=pub.dev)](https://pub.dev/packages/llm_config_presets) | [![llm_config_presets Pub Points](https://img.shields.io/pub/points/llm_config_presets?label=Pub%20Points)](https://pub.dev/packages/llm_config_presets/score) | Provides [15 service presets](docs/guide.md#built-in-services), including DeepSeek, OpenAI and Ollama. |

## Common calls

| Task | API |
| --- | --- |
| List provider presets | `ProviderPresets.all` |
| Create a connection from a preset | `ProviderPresets.deepSeek.create(id: 'work')` |
| Get the default for translation | `registry.resolve('translate')` |
| Use a specific model | `registry.resolve('translate', selected: model.ref)` |
| Check the whole configuration | `registry.validate()` |
| Export the configuration | `registry.toJson()` |

---

English · [简体中文](README.zh-CN.md) · [Usage guide](docs/guide.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [License](LICENSE)
