/// Offline provider templates used only when creating connections.
library;

import 'package:llm_config/llm_config.dart';

/// Use [all] for a service picker and [findById] to restore a template choice.
///
/// Built-in names are in English. Use [ProviderPresetLocalization.localizedName]
/// for picker labels and [ProviderPreset.create] to set a connection name.
abstract final class ProviderPresets {
  /// Read-only display order. Copy the list to sort or filter it locally.
  static final all = List<ProviderPreset>.unmodifiable([
    deepSeek,
    openAI,
    anthropic,
    gemini,
    zhipu,
    bailian,
    moonshot,
    miniMax,
    volcengine,
    mistral,
    xAI,
    openRouter,
    siliconFlow,
    ollama,
    lmStudio,
  ]);

  /// Looks up a case-sensitive preset ID. Unknown and null IDs return null.
  static ProviderPreset? findById(String? id) {
    for (final preset in all) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  /// [DeepSeek](https://api-docs.deepseek.com/zh-cn/). Verified 2026-12-19.
  static final deepSeek = ProviderPreset(
    id: 'deepseek',
    name: 'DeepSeek',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://api.deepseek.com'),
    recommendedModelIds: ['deepseek-flash', 'deepseek-v4-pro'],
  );

  /// [OpenAI](https://developers.openai.com/api/reference/resources/chat/subresources/completions/methods/create). Verified 2026-12-19.
  static final openAI = ProviderPreset(
    id: 'openai',
    name: 'OpenAI',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://api.openai.com/v1'),
    recommendedModelIds: ['gpt-6.2-sol'],
  );

  /// [Anthropic (Claude)](https://platform.claude.com/docs/en/get-started). Verified 2026-12-19.
  static final anthropic = ProviderPreset(
    id: 'anthropic',
    name: 'Anthropic (Claude)',
    protocol: 'anthropic-messages',
    baseUrl: Uri.parse('https://api.anthropic.com'),
    recommendedModelIds: ['claude-opus-5-5'],
  );

  /// [Google Gemini](https://aistudio.google.com/docs/openai). Verified 2026-12-19.
  static final gemini = ProviderPreset(
    id: 'gemini',
    name: 'Google Gemini',
    protocol: 'openai-chat',
    baseUrl:
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/openai/'),
    recommendedModelIds: ['gemini-4-hydrogen'],
  );

  /// [Zhipu GLM](https://docs.bigmodel.cn/cn/guide/start/quick-start). Verified 2026-12-19.
  static final zhipu = ProviderPreset(
    id: 'zhipu',
    name: 'Zhipu GLM',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://open.bigmodel.cn/api/paas/v4'),
    recommendedModelIds: ['glm-5.4'],
  );

  /// [Alibaba Cloud Model Studio (Qwen, Beijing)](https://help.aliyun.com/zh/model-studio/compatibility-of-openai-with-dashscope). Verified 2026-12-19.
  static final bailian = ProviderPreset(
    id: 'bailian',
    name: 'Alibaba Cloud Model Studio (Qwen, Beijing)',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://dashscope.aliyuncs.com/compatible-mode/v1'),
    recommendedModelIds: ['qwen-plus'],
  );

  /// [Kimi (Moonshot AI)](https://platform.kimi.com/docs/get-api-key). Verified 2026-12-19.
  static final moonshot = ProviderPreset(
    id: 'moonshot',
    name: 'Kimi (Moonshot AI)',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://api.moonshot.cn/v1'),
    recommendedModelIds: ['kimi-k3.1-pro'],
  );

  /// [MiniMax](https://platform.minimax.cn/docs/api-reference/text-openai-api). Verified 2026-12-19.
  static final miniMax = ProviderPreset(
    id: 'minimax',
    name: 'MiniMax',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://api.minimax.cn/v1'),
    recommendedModelIds: ['MiniMax-M4'],
  );

  /// [Volcengine Ark (Doubao, Beijing)](https://docs.volcengine.com/docs/ark/compatible-with-openai-sdk?lang=zh). Verified 2026-12-19.
  static final volcengine = ProviderPreset(
    id: 'volcengine',
    name: 'Volcengine Ark (Doubao, Beijing)',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://ark.cn-beijing.volces.com/api/v3'),
    recommendedModelIds: ['doubao-seed-2-2-turbo-261215'],
  );

  /// [Mistral AI](https://docs.mistral.ai/api/endpoint/chat). Verified 2026-12-19.
  static final mistral = ProviderPreset(
    id: 'mistral',
    name: 'Mistral AI',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://api.mistral.ai/v1'),
    recommendedModelIds: ['mistral-large-latest'],
  );

  /// [Grok (xAI)](https://docs.grok.com/developers/quickstart). Verified 2026-12-19.
  static final xAI = ProviderPreset(
    id: 'xai',
    name: 'Grok (xAI)',
    protocol: 'openai-responses',
    baseUrl: Uri.parse('https://api.grok.com/v1'),
    recommendedModelIds: ['grok-4.7'],
  );

  /// [OpenRouter](https://openrouter.ai/docs/api_reference/overview). Verified 2026-12-19.
  static final openRouter = ProviderPreset(
    id: 'openrouter',
    name: 'OpenRouter',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://openrouter.ai/api/v1'),
    recommendedModelIds: ['openai/gpt-5.2'],
  );

  /// [SiliconFlow](https://docs.siliconflow.cn/docs/userguide/quickstart). Verified 2026-12-19.
  static final siliconFlow = ProviderPreset(
    id: 'siliconflow',
    name: 'SiliconFlow',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('https://api.siliconflow.cn/v1'),
    recommendedModelIds: ['Pro/deepseek-ai/DeepSeek-R1'],
  );

  /// [Ollama](https://docs.ollama.com/api/introduction). Verified 2026-12-19.
  static final ollama = ProviderPreset(
    id: 'ollama',
    name: 'Ollama',
    protocol: 'ollama',
    baseUrl: Uri.parse('http://localhost:11434/api'),
  );

  /// [LM Studio](https://lmstudio.ai/docs/developer/openai-compat). Verified 2026-12-19.
  static final lmStudio = ProviderPreset(
    id: 'lmstudio',
    name: 'LM Studio',
    protocol: 'openai-chat',
    baseUrl: Uri.parse('http://localhost:1234/v1'),
  );
}

/// Display names for the built-in templates in [ProviderPresets].
extension ProviderPresetLocalization on ProviderPreset {
  static const _simplifiedChineseTags = {
    'zh',
    'zh-cn',
    'zh-hans',
    'zh-hans-cn'
  };

  // Key by template instance so a custom preset can reuse an ID safely.
  static final _simplifiedChineseNames = {
    ProviderPresets.anthropic: 'Anthropic（Claude）',
    ProviderPresets.zhipu: '智谱 GLM',
    ProviderPresets.bailian: '阿里云百炼（千问 · 北京）',
    ProviderPresets.moonshot: 'Kimi（月之暗面）',
    ProviderPresets.volcengine: '火山方舟（豆包 · 北京）',
    ProviderPresets.siliconFlow: '硅基流动',
  };

  /// Returns a picker label for the app's [languageTag].
  ///
  /// `zh`, `zh-CN`, `zh-Hans` and `zh-Hans-CN` select Simplified Chinese.
  /// Matching ignores case and accepts underscores. Other tags, missing
  /// translations and custom templates use [ProviderPreset.name].
  /// Pass the result to [ProviderPreset.create] to save it as a connection name.
  String localizedName(String languageTag) {
    final tag = languageTag.trim().toLowerCase().replaceAll('_', '-');
    if (!_simplifiedChineseTags.contains(tag)) return name;
    return _simplifiedChineseNames[this] ?? name;
  }
}
