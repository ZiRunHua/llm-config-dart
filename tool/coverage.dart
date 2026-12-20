import 'dart:io';

const packages = ['llm_config', 'llm_config_presets'];

// Each package runs its own VM suite. Count only its production source lines.
({int hit, int total}) lineCoverage(String package) {
  final root = Directory('packages/$package').absolute.uri;
  final lib = root.resolve('lib/').toString();
  final lcov = File.fromUri(root.resolve('coverage/lcov.info'));
  var inLibrary = false;
  var hit = 0;
  var total = 0;
  for (final line in lcov.readAsLinesSync()) {
    if (line.startsWith('SF:')) {
      final source = root.resolveUri(File(line.substring(3)).uri);
      inLibrary = source.toString().startsWith(lib);
    } else if (inLibrary && line.startsWith('DA:')) {
      total++;
      if (int.parse(line.split(',')[1]) > 0) hit++;
    }
  }
  if (total == 0) throw StateError('No library coverage for $package');
  return (hit: hit, total: total);
}

String percentage(int hit, int total) =>
    '${(100 * hit / total).toStringAsFixed(2)}%';

void main() {
  var hits = 0;
  var lines = 0;
  print('## Dart VM line coverage\n');
  print('| Package | Lines hit | Executable lines | Coverage |');
  print('| --- | ---: | ---: | ---: |');
  for (final package in packages) {
    final (:hit, :total) = lineCoverage(package);
    hits += hit;
    lines += total;
    print('| `$package` | $hit | $total | ${percentage(hit, total)} |');
  }
  final combined = percentage(hits, lines);
  print('| **Combined** | $hits | $lines | **$combined** |');

  final output = Platform.environment['GITHUB_OUTPUT'];
  if (output != null) {
    File(output)
        .writeAsStringSync('percentage=$combined\n', mode: FileMode.append);
  }
}
