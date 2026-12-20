import 'package:llm_config/llm_config.dart';
import 'package:llm_config_presets/llm_config_presets.dart';

/// 模拟从候选列表按稳定 ID 选中两个预设。账号和模型由笔记应用创建。
ModelRegistry createNotesRegistry() {
  final options = ProviderPresets.all;
  final cloud = options.singleWhere((option) => option.id == 'deepseek');
  final local = options.singleWhere((option) => option.id == 'ollama');

  final personal = cloud.create(
    id: 'personal',
    name: '个人账号',
    credentialRef: 'vault/personal',
  );
  final work = cloud.create(
    id: 'work',
    name: '工作账号',
    credentialRef: 'vault/work',
  );
  final device = local.create(id: 'device', name: '本机');

  ModelConfig chat(ProviderConfig provider, String apiModelId) => ModelConfig(
        providerId: provider.id,
        localId: 'chat',
        apiModelId: apiModelId,
        displayName: '通用',
      );

  final personalChat = chat(personal, 'demo/Chat-V1');
  final workChat = chat(work, 'demo/Chat-V1');
  final offline = chat(device, 'demo-local:8b');

  return ModelRegistry(
    providers: [personal, work, device],
    models: [personalChat, workChat, offline],
    defaults: {
      'notes.translate': personalChat.ref,
      'notes.summary': workChat.ref,
      'notes.polish': personalChat.ref,
      'notes.extract_tags': offline.ref,
    },
  );
}
