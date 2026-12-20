import 'package:llm_config/llm_config.dart';
import 'package:llm_config_presets/llm_config_presets.dart';
import 'package:test/test.dart';

void main() {
  test('22 默认列表的顺序、静态入口和厂商配置一致', () {
    final checked = <ProviderPreset>[];

    void check(ProviderPreset preset, String id, String name, String url,
        List<String> models,
        {String protocol = 'openai-chat'}) {
      checked.add(preset);
      expect(preset.id, id);
      expect(preset.name, name, reason: id);
      expect(preset.create(id: 'account').name, name, reason: id);
      expect(preset.baseUrl.toString(), url, reason: id);
      expect(preset.protocol, protocol, reason: id);
      expect(preset.recommendedModelIds, models, reason: id);
      expect(ProviderPresets.findById(id), same(preset));
    }

    check(ProviderPresets.deepSeek, 'deepseek', 'DeepSeek',
        'https://api.deepseek.com', ['deepseek-flash', 'deepseek-v4-pro']);
    check(ProviderPresets.openAI, 'openai', 'OpenAI',
        'https://api.openai.com/v1', ['gpt-6.2-sol']);
    check(ProviderPresets.anthropic, 'anthropic', 'Anthropic (Claude)',
        'https://api.anthropic.com', ['claude-opus-5-5'],
        protocol: 'anthropic-messages');
    check(
        ProviderPresets.gemini,
        'gemini',
        'Google Gemini',
        'https://generativelanguage.googleapis.com/v1beta/openai/',
        ['gemini-4-hydrogen']);
    check(ProviderPresets.zhipu, 'zhipu', 'Zhipu GLM',
        'https://open.bigmodel.cn/api/paas/v4', ['glm-5.4']);
    check(
        ProviderPresets.bailian,
        'bailian',
        'Alibaba Cloud Model Studio (Qwen, Beijing)',
        'https://dashscope.aliyuncs.com/compatible-mode/v1',
        ['qwen-plus']);
    check(ProviderPresets.moonshot, 'moonshot', 'Kimi (Moonshot AI)',
        'https://api.moonshot.cn/v1', ['kimi-k3.1-pro']);
    check(ProviderPresets.miniMax, 'minimax', 'MiniMax',
        'https://api.minimax.cn/v1', ['MiniMax-M4']);
    check(
        ProviderPresets.volcengine,
        'volcengine',
        'Volcengine Ark (Doubao, Beijing)',
        'https://ark.cn-beijing.volces.com/api/v3',
        ['doubao-seed-2-2-turbo-261215']);
    check(ProviderPresets.mistral, 'mistral', 'Mistral AI',
        'https://api.mistral.ai/v1', ['mistral-large-latest']);
    check(ProviderPresets.xAI, 'xai', 'Grok (xAI)', 'https://api.grok.com/v1',
        ['grok-4.7'],
        protocol: 'openai-responses');
    check(ProviderPresets.openRouter, 'openrouter', 'OpenRouter',
        'https://openrouter.ai/api/v1', ['openai/gpt-5.2']);
    check(ProviderPresets.siliconFlow, 'siliconflow', 'SiliconFlow',
        'https://api.siliconflow.cn/v1', ['Pro/deepseek-ai/DeepSeek-R1']);
    check(ProviderPresets.ollama, 'ollama', 'Ollama',
        'http://localhost:11434/api', [],
        protocol: 'ollama');
    check(ProviderPresets.lmStudio, 'lmstudio', 'LM Studio',
        'http://localhost:1234/v1', []);

    final all = ProviderPresets.all;
    expect(all, orderedEquals(checked));
    expect(all.map((p) => p.id).toSet(), hasLength(15));
    expect(() => all.clear(), throwsUnsupportedError);
    for (final preset in all) {
      expect(
          () => preset.recommendedModelIds.add('demo'), throwsUnsupportedError);
    }
  });

  test('23 宿主可筛选、重排和追加选项，内置列表与精确查找不变', () {
    final original = List.of(ProviderPresets.all);
    final custom = ProviderPreset(
      id: 'my-gateway',
      name: '团队网关',
      protocol: 'company-chat',
      baseUrl: Uri.parse('https://gateway.example.com/team/v1'),
    );
    final options = [
      ...ProviderPresets.all.where((p) => p.protocol == 'openai-chat'),
      custom,
    ]..sort((a, b) => a.name.compareTo(b.name));
    expect(options, contains(custom));
    expect(options, isNot(contains(ProviderPresets.ollama)));
    expect(ProviderPresets.all, orderedEquals(original));
    for (final id in [null, '', 'DeepSeek', ' deepseek', custom.id]) {
      expect(ProviderPresets.findById(id), isNull);
    }
  });

  test('33 全部预设都可在英文和简体中文之间切换，默认名与顺序不变', () {
    const translated = {
      'anthropic': 'Anthropic（Claude）',
      'zhipu': '智谱 GLM',
      'bailian': '阿里云百炼（千问 · 北京）',
      'moonshot': 'Kimi（月之暗面）',
      'volcengine': '火山方舟（豆包 · 北京）',
      'siliconflow': '硅基流动',
    };
    final original = List.of(ProviderPresets.all);
    for (final preset in original) {
      final english = preset.name;
      final chinese = translated[preset.id] ?? english;
      expect(preset.localizedName('zh-CN'), chinese, reason: preset.id);
      expect(preset.localizedName('en'), english, reason: preset.id);
      expect(preset.localizedName('zh'), chinese, reason: preset.id);
      expect(preset.name, english);
      expect(ProviderPresets.findById(preset.id), same(preset));
    }
    expect(ProviderPresets.all, orderedEquals(original));
  });

  test('33 识别简体中文标签，繁体中文、空值和其他语言回退到英文', () {
    final preset = ProviderPresets.bailian;
    for (final tag in [
      'zh',
      'zh-CN',
      'zh-Hans',
      'zh-Hans-CN',
      ' ZH_hans_cn '
    ]) {
      expect(preset.localizedName(tag), '阿里云百炼（千问 · 北京）', reason: tag);
    }
    for (final tag in [
      'en',
      'en-US',
      'en-GB',
      'zh-TW',
      'zh_Hant',
      'zh-Hant-TW',
      'zh-HK',
      'ja',
      'ko',
      '',
      ' ',
      'zh-unknown',
    ]) {
      expect(preset.localizedName(tag), preset.name, reason: tag);
    }
  });

  test('33 自定义模板使用自己的名称，即使 ID 与内置模板相同', () {
    for (final id in [null, 'my-service', 'bailian']) {
      final custom = ProviderPreset(
        id: id,
        name: 'Team gateway',
        protocol: 'company-chat',
        baseUrl: Uri.parse('https://gateway.example.com/v1'),
      );
      expect(custom.localizedName('zh-CN'), custom.name);
      expect(custom.localizedName('en'), custom.name);
    }
  });
}
