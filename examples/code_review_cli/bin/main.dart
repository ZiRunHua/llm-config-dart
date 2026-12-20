import 'dart:io';

import 'package:code_review_cli/code_review_cli.dart';
import 'package:llm_config/llm_config.dart';

void main(List<String> args) {
  if (args.length < 2 || args.length > 3 || !purposes.contains(args[1])) {
    stderr.writeln('用法 dart run bin/main.dart <配置文件> <用途> [仓库名]');
    stderr.writeln('可用用途 ${purposes.join('、')}');
    exitCode = 64;
    return;
  }

  try {
    final config = decodeConfigJson(File(args[0]).readAsStringSync());
    final target = resolveTask(config, args[1],
        repository: args.length == 3 ? args[2] : null);
    stdout.writeln(
        '${args[1]} → ${target.provider.id} / ${target.model.apiModelId}');
    return;
  } on FileSystemException {
    stderr.writeln('无法读取配置文件，请检查路径和 UTF-8 编码。');
  } on ConfigException catch (error) {
    stderr.writeln(error.issue);
  } on UnknownRepository {
    stderr.writeln('unknownRepository at repositories');
  }
  exitCode = 1;
}
