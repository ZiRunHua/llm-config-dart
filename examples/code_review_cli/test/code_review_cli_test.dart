import 'dart:convert';
import 'dart:io';

import 'package:code_review_cli/code_review_cli.dart';
import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

const example = 'config/example.json';
const review = 'code.review';
const privateRepo = 'private-demo';

Map<String, dynamic> readConfig() =>
    jsonDecode(File(example).readAsStringSync());

Future<ProcessResult> runCli(List<String> args) =>
    Process.run(Platform.resolvedExecutable, ['bin/main.dart', ...args],
        stdoutEncoding: utf8, stderrEncoding: utf8);

/// 用真实文件和独立进程检查退出码、标准输出和错误输出。
Future<void> expectFailure(String text, String diagnostic,
    {String? repository}) async {
  final dir = Directory.systemTemp.createTempSync('code_review_cli_');
  final file = File.fromUri(dir.uri.resolve('config.json'));
  file.writeAsStringSync(text);
  addTearDown(() {
    file.deleteSync();
    dir.deleteSync();
  });
  final result =
      await runCli([file.path, review, if (repository != null) repository]);
  expect(result.exitCode, 1);
  expect(result.stdout, isEmpty);
  expect(result.stderr, contains(diagnostic));
  for (final marker in [
    'fictional-marker',
    'gateway.example.com',
    'vault/',
    'Stack trace'
  ]) {
    expect(result.stderr, isNot(contains(marker)));
  }
}

void main() {
  test('手填 JSON 的四个用途保留网关路径、自定义协议和准确的模型 ID', () {
    final config = readConfig();
    for (final (purpose, provider) in [
      (review, 'company'),
      ('code.commit_message', 'local'),
      ('code.explain', 'local'),
      ('code.generate_tests', 'company'),
    ]) {
      final target = resolveTask(config, purpose);
      final local = provider == 'local';
      expect(target.provider.id, provider);
      expect(
          target.provider.baseUrl.toString(),
          local
              ? 'http://localhost:9000/api'
              : 'https://gateway.example.com/teams/dev/v2');
      expect(
          target.provider.protocol, local ? 'local-code' : 'company-review-v2');
      expect(target.provider.credentialRef, local ? null : 'vault/code-review');
      expect(target.model.ref, (providerId: provider, localId: 'coder'));
      expect(
          target.model.apiModelId, local ? 'demo-code:7b' : 'demo/Code-V2.1');
    }
  });

  test('仓库显式选择覆盖默认值，命令行成功时只报告目标', () async {
    final config = readConfig();
    final selected = resolveTask(config, review, repository: privateRepo);
    expect(selected.provider.baseUrl, Uri.parse('http://localhost:9000/api'));
    expect(selected.provider.protocol, 'local-code');
    expect(selected.provider.credentialRef, isNull);
    expect(selected.model.apiModelId, 'demo-code:7b');
    expect(resolveTask(config, review).provider.id, 'company');

    for (final (repo, target) in [
      (null, 'company / demo/Code-V2.1'),
      (privateRepo, 'local / demo-code:7b'),
    ]) {
      final result = await runCli([example, review, if (repo != null) repo]);
      expect(result.exitCode, 0);
      expect(result.stderr, isEmpty);
      expect(result.stdout, contains(target));
      expect(result.stdout, isNot(contains('vault/')));
      expect(result.stdout, isNot(contains('http')));
    }
  });

  test('31 嵌套注册表的非整数版本不会被当成版本 1 执行', () async {
    final text = jsonEncode(readConfig());
    await expectFailure(
      text.replaceFirst('"schemaVersion":1', '"schemaVersion":1e0'),
      'invalidJson at schemaVersion',
      repository: privateRepo,
    );
  });

  test('语法损坏只报告 JSON 偏移，结构错误定位到字段', () async {
    await expectFailure('{"fictional-marker":', r'invalidJson at $ (offset ');
    final config = readConfig();
    config['registry']['models'][0]['enabled'] = 'fictional-marker';
    await expectFailure(jsonEncode(config), 'invalidJson at models[0].enabled');
  });

  test('文件不存在和 UTF-8 损坏均报告读取失败，不输出路径或内容', () async {
    final dir = Directory.systemTemp.createTempSync('code_review_cli_');
    final file = File.fromUri(dir.uri.resolve('fictional-marker.json'));
    addTearDown(() {
      if (file.existsSync()) file.deleteSync();
      dir.deleteSync();
    });
    for (final exists in [false, true]) {
      if (exists) file.writeAsBytesSync([0xff, 0x80]);
      final result = await runCli([file.path, review]);
      expect(result.exitCode, 1);
      expect(result.stdout, isEmpty);
      expect(result.stderr, contains('无法读取配置文件'));
      expect(result.stderr, isNot(contains('fictional-marker')));
    }
  });

  test('同名仓库不按顺序选接收方，拒绝转义等价的仓库名', () async {
    final registry = jsonEncode(readConfig()['registry']);
    const local = '"fictional-marker":{"providerId":"local","localId":"coder"}';
    const cloud =
        '"fictional-marker":{"providerId":"company","localId":"coder"}';
    for (final second in [cloud, cloud.replaceFirst('f', r'\u0066')]) {
      for (final pair in ['$local,$second', '$second,$local']) {
        await expectFailure(
          '{"registry":$registry,"repositories":{$pair}}',
          'duplicateJsonKey',
          repository: 'fictional-marker',
        );
      }
    }
  });

  test('未选中的仓库和注册表的嵌套对象也拒绝重复键', () async {
    final config = readConfig();
    final registry = jsonEncode(config['registry']);
    const broken =
        r'{"providerId":"fictional-marker","provider\u0049d":"local","localId":"coder"}';
    await expectFailure(
      '{"registry":$registry,"repositories":{"other":$broken}}',
      'duplicateJsonKey',
    );
    final duplicate = registry.replaceFirst('"baseUrl":',
        '"baseUrl":"https://fictional-marker.example.com","baseUrl":');
    await expectFailure(
      '{"registry":$duplicate,"repositories":{}}',
      'duplicateJsonKey',
    );
  });

  test('区分宿主文件中的注册表和仓库选择结构错误', () async {
    await expectFailure('{}', 'invalidJson at registry');
    final config = readConfig();
    config['repositories'] = 'fictional-marker';
    await expectFailure(jsonEncode(config), 'invalidJson at repositories');
  });

  test('不允许含凭据的基础地址，诊断不带输入内容', () async {
    final config = readConfig();
    config['registry']['providers'][0]['baseUrl'] =
        'https://gateway.example.com/v2?token=fictional-marker';
    await expectFailure(
        jsonEncode(config), 'invalidBaseUrl at providers[0].baseUrl');
  });

  test('即使指定了有效仓库模型，其他用途失效也阻止 CLI 执行', () async {
    final config = readConfig();
    config['registry']['defaults']['code.explain']['localId'] =
        'fictional-marker';
    final registry = ModelRegistry.fromJson(config['registry']);
    expect(registry.resolve(review).provider.id, 'company');
    await expectFailure(
        jsonEncode(config), "modelNotFound at defaults['code.explain']",
        repository: privateRepo);
  });

  test('仓库记录损坏或目标缺失时定位到记录，不回退或泄露仓库名', () async {
    final config = readConfig();
    const repo = 'fictional-marker';
    for (final (ref, diagnostic) in [
      (null, 'invalidJson at repositories[1]'),
      ({'providerId': 'local'}, 'invalidJson at repositories[1].localId'),
      (
        {'providerId': 'local', 'localId': ' '},
        'blankField at repositories[1].localId'
      ),
      (
        {'providerId': 'local', 'localId': 'missing'},
        'modelNotFound at repositories[1]'
      ),
    ]) {
      config['repositories'][repo] = ref;
      await expectFailure(jsonEncode(config), diagnostic, repository: repo);
    }
  });

  test('禁用的模型未被默认用途引用，仍可拒绝指向它的仓库选择', () async {
    final config = readConfig();
    config['registry']['models'].add({
      ...config['registry']['models'][1] as Map,
      'localId': 'archived',
      'enabled': false,
    });
    config['repositories'][privateRepo]['localId'] = 'archived';
    await expectFailure(jsonEncode(config), 'modelDisabled at repositories[0]',
        repository: privateRepo);
  });

  test('整份配置检查包括未选中仓库的引用', () async {
    final config = readConfig();
    config['repositories'][privateRepo]['providerId'] = 'fictional-marker';
    await expectFailure(
        jsonEncode(config), 'providerNotFound at repositories[0]');
  });

  test('指定未知仓库不使用默认服务，用途拼写错误返回用法', () async {
    await expectFailure(
        jsonEncode(readConfig()), 'unknownRepository at repositories',
        repository: 'fictional-marker');
    final result = await runCli([example, 'fictional-marker']);
    expect(result.exitCode, 64);
    expect(result.stdout, isEmpty);
    expect(result.stderr, contains(review));
    expect(result.stderr, isNot(contains('fictional-marker')));
  });
}
