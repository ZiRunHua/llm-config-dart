import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

void main() {
  final originalUrl = Uri.parse('https://gateway.example.com/team/v1');
  final branchUrl = Uri.parse('https://branch.example.com/v1');

  test('03 覆盖仅作用于一条连接，推荐列表和已创建的连接都是快照', () {
    final suggestions = ['demo/Chat-V1'];
    var preset = ProviderPreset(
      name: '团队网关',
      protocol: 'company-chat',
      baseUrl: originalUrl,
      recommendedModelIds: suggestions,
    );
    final branch = preset.create(
      id: 'branch',
      name: '分部',
      protocol: 'branch-chat',
      baseUrl: branchUrl,
    );
    final team = preset.create(id: 'team');
    expect(preset.id, isNull);
    suggestions.clear();
    expect(preset.recommendedModelIds, ['demo/Chat-V1']);
    expect(() => preset.recommendedModelIds.clear(), throwsUnsupportedError);
    expect(preset.baseUrl, originalUrl);
    expect(preset.protocol, 'company-chat');
    expect(preset.name, '团队网关');

    preset = ProviderPreset(
      name: '新模板',
      protocol: 'new-chat',
      baseUrl: Uri.parse('https://new.example.com/v1'),
    );
    expect(preset.recommendedModelIds, isEmpty);
    expect(branch.name, '分部');
    expect(branch.baseUrl, branchUrl);
    expect(branch.protocol, 'branch-chat');
    expect(team.name, '团队网关');
    expect(team.baseUrl, originalUrl);
    expect(team.protocol, 'company-chat');
    final registry = ModelRegistry(providers: [branch, team], models: []);
    expect(registry.validate(), isEmpty);
    expect(registry.models, isEmpty);
    expect(registry.defaults, isEmpty);
  });

  test('12 更换接收方时预设不沿用上一次创建连接的凭据', () {
    final preset = ProviderPreset(
      id: 'template',
      name: '团队网关',
      protocol: 'company-chat',
      baseUrl: originalUrl,
    );
    final team = preset.create(id: 'team', credentialRef: 'vault/team');
    final branch = preset.create(id: 'branch', baseUrl: branchUrl);
    expect(preset.id, 'template');
    expect(team.id, 'team');
    expect(branch.id, 'branch');
    expect(branch.credentialRef, isNull);
    expect(team.credentialRef, 'vault/team');
    expect(team.baseUrl, originalUrl);
  });
}
