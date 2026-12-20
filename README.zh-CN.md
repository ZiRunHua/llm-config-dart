# LLM Config for Dart

[![main 分支的 Dart CI](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/ci.yml)
[![main 分支的 Flutter CI](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/flutter.yml/badge.svg?branch=main)](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/flutter.yml)
[![两个包的 Dart VM 行覆盖率](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapi.github.com%2Frepos%2FZiRunHua%2Fllm-config-dart%2Fcommits%2Fmain%2Fcheck-runs%3Fcheck_name%3Ddart-line-coverage%26per_page%3D1&query=%24.check_runs%5B0%5D.output.title&label=coverage&color=blue)](https://github.com/ZiRunHua/llm-config-dart/actions/workflows/coverage.yml)
[![Dart SDK ^3.0.0](https://img.shields.io/badge/Dart-%5E3.0.0-0175C2?logo=dart&logoColor=white)](packages/llm_config/pubspec.yaml)
[![支持 Flutter](https://img.shields.io/badge/Flutter-compatible-02569B?logo=flutter&logoColor=white)](docs/guide.zh-CN.md#安装)
[![BSD-3-Clause 许可证](https://img.shields.io/badge/License-BSD--3--Clause-357A38)](LICENSE)

面向 Dart 和 Flutter 的轻量级大语言模型配置管理库，不依赖特定的推理 SDK。

## Packages

| 包名 | 版本 | Pub Points | 说明 |
| --- | --- | --- | --- |
| [llm_config](packages/llm_config/README.md) | [![llm_config 在 pub.dev 的版本](https://img.shields.io/pub/v/llm_config?label=pub.dev)](https://pub.dev/packages/llm_config) | [![llm_config Pub Points](https://img.shields.io/pub/points/llm_config?label=Pub%20Points)](https://pub.dev/packages/llm_config/score) | 管理服务连接、模型和用途绑定，零第三方运行时依赖。 |
| [llm_config_presets](packages/llm_config_presets/README.md) | [![llm_config_presets 在 pub.dev 的版本](https://img.shields.io/pub/v/llm_config_presets?label=pub.dev)](https://pub.dev/packages/llm_config_presets) | [![llm_config_presets Pub Points](https://img.shields.io/pub/points/llm_config_presets?label=Pub%20Points)](https://pub.dev/packages/llm_config_presets/score) | 提供 DeepSeek、OpenAI、Ollama 等 [15 个厂商预设](docs/guide.zh-CN.md#内置服务列表)。 |

## 常用方法

| 操作 | 方法 |
| --- | --- |
| 获取厂商预设 | `ProviderPresets.all` |
| 创建服务连接 | `ProviderPresets.deepSeek.create(id: 'work')` |
| 获取翻译的默认模型 | `registry.resolve('translate')` |
| 指定模型 | `registry.resolve('translate', selected: model.ref)` |
| 校验配置 | `registry.validate()` |
| 导出配置 | `registry.toJson()` |

---

[English](README.md) · 简体中文 · [详细指南](docs/guide.zh-CN.md) · [贡献指南](CONTRIBUTING.md) · [安全说明](SECURITY.md) · [许可证](LICENSE)
