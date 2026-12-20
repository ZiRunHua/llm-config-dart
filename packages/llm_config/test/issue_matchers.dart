import 'package:llm_config/llm_config.dart';
import 'package:test/test.dart';

Matcher issueAt(ConfigIssueCode code, String path) => isA<ConfigIssue>()
    .having((issue) => issue.code, 'code', code)
    .having((issue) => issue.path, 'path', path);

Matcher throwsIssue(ConfigIssueCode code, String path) =>
    throwsA(isA<ConfigException>()
        .having((e) => e.issue, 'issue', issueAt(code, path)));
