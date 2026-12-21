import 'dart:io';

import 'package:args/args.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:yaml/yaml.dart';

class PackageInfo {
  PackageInfo({
    required this.name,
    required this.directory,
    required this.pubspec,
  });

  final String name;
  final Directory directory;
  final YamlMap pubspec;

  File get pubspecFile => File('${directory.path}/pubspec.yaml');
  File get changelogFile => File('${directory.path}/CHANGELOG.md');
}

/// Packages that build on `maplibre` and have versions of their own. The
/// release checks skip them; `--package` checks one of them on its own.
const _pluginPackages = {'maplibre_geolocator'};

void main(List<String> arguments) {
  final parser = ArgParser()
    ..addOption(
      'version',
      abbr: 'v',
      help: 'Release version, e.g. 0.3.4 or 0.3.4+1',
    )
    ..addOption(
      'package',
      abbr: 'p',
      help:
          'Check only this plugin package, e.g. maplibre_geolocator, '
          'released from the tag {package}-v{version}',
      allowed: _pluginPackages,
    );

  late ArgResults results;
  try {
    results = parser.parse(arguments);
  } on FormatException catch (error) {
    _fail('Argument error: ${error.message}\n${parser.usage}');
  }

  final versionString = (results['version'] as String?)?.trim();
  if (versionString == null || versionString.isEmpty) {
    _fail('Missing required --version argument.\n${parser.usage}');
  }

  final version = _parseVersion(versionString);

  final pluginName = results['package'] as String?;
  if (pluginName != null) {
    _checkPlugin(pluginName, versionString);
    return;
  }

  final expectedConstraint = '^$versionString';

  final packages = _collectPackages(
    Directory('packages'),
  ).where((package) => !_pluginPackages.contains(package.name)).toList();
  final packageNames = packages.map((package) => package.name).toSet();

  for (final package in packages) {
    _ensure(
      package.pubspec['version'] == versionString,
      '${package.pubspecFile.path} version must be $versionString',
    );

    final dependencies = _readDependencyMap(package.pubspec, 'dependencies');
    for (final entry in dependencies.entries) {
      if (!packageNames.contains(entry.key)) {
        continue;
      }
      final constraint = entry.value;
      _ensure(
        constraint is String && constraint == expectedConstraint,
        '${package.name} -> ${entry.key} constraint must be $expectedConstraint',
      );
    }

    _ensureChangelogEntry(package.changelogFile, versionString);
  }

  final examplePubspec = File('examples/pubspec.yaml');
  if (examplePubspec.existsSync()) {
    final exampleYaml = _loadYamlFile(examplePubspec);
    final exampleDependencies = _readDependencyMap(exampleYaml, 'dependencies');
    if (exampleDependencies.containsKey('maplibre')) {
      _ensure(
        exampleDependencies['maplibre'] == expectedConstraint,
        '${examplePubspec.path} maplibre constraint must be $expectedConstraint',
      );
    }
  }

  _ensureDocumentationVersion(version);
  _ensureScreenshotLinks();

  final releaseNotesPackage = _selectReleaseNotesPackage(packages);
  final releaseNotes = _buildReleaseNotes(
    releaseNotesPackage.changelogFile,
    version,
  );
  final notesPath = 'build/release_notes.txt';
  _writeReleaseNotes(notesPath, releaseNotes);
  _writeGithubOutput('release_notes_path', notesPath);
  _writeGithubMultilineOutput('release_body', releaseNotes);
}

/// Checks the version and changelog of a plugin package, which is released
/// on its own and writes the package directory to the GitHub output.
void _checkPlugin(String name, String version) {
  final package = _collectPackages(
    Directory('packages'),
  ).where((package) => package.name == name).firstOrNull;
  if (package == null) {
    _fail('Missing package $name under packages');
  }
  _ensure(
    package.pubspec['version'] == version,
    '${package.pubspecFile.path} version must be $version',
  );
  _ensureChangelogEntry(package.changelogFile, version);
  _writeGithubOutput('directory', package.directory.path);
}

Version _parseVersion(String value) {
  try {
    return Version.parse(value.trim());
  } on FormatException catch (error) {
    _fail('Invalid version format: ${error.message}');
  }
}

YamlMap _loadYamlFile(File file) {
  if (!file.existsSync()) {
    _fail('Missing file: ${file.path}');
  }
  final content = file.readAsStringSync();
  final data = loadYaml(content);
  if (data is! YamlMap) {
    _fail('Unexpected YAML structure in ${file.path}');
  }
  return data;
}

void _ensure(bool condition, String message) {
  if (!condition) {
    _fail(message);
  }
}

void _ensureChangelogEntry(File changelog, String version) {
  if (!changelog.existsSync()) {
    _fail('Missing file: ${changelog.path}');
  }
  final content = changelog.readAsStringSync();
  final headerPattern = RegExp(
    '^##\\s+${RegExp.escape(version)}\\b',
    multiLine: true,
  );
  if (!headerPattern.hasMatch(content)) {
    _fail('Missing changelog entry for $version in ${changelog.path}');
  }
}

void _ensureDocumentationVersion(Version version) {
  final versionFormatted = 'v${version.major}.${version.minor - 1}.x';
  final upgradeFile = File(
    'website/docs/migrate/upgrade-from-$versionFormatted.md',
  );
  if (!upgradeFile.existsSync()) {
    _fail('Missing file: ${upgradeFile.path}');
  }
}

/// Checks that the raw links to images of the repository, in the READMEs, the
/// docs and the dartdoc, name one commit, and that each file exists there.
/// Pinned links keep the published docs independent of later changes.
void _ensureScreenshotLinks() {
  final files = Process.runSync('git', ['ls-files', '*.md', '*.dart']);
  _ensure(files.exitCode == 0, 'git ls-files failed: ${files.stderr}');
  final link = RegExp(
    r'''raw\.githubusercontent\.com/maplibre/flutter-maplibre/([^/'\s]+)/'''
    r'''([^)\s"'`]+)''',
  );
  final commits = <String, String>{};
  for (final path in (files.stdout as String).trim().split('\n')) {
    final file = File(path);
    if (path.isEmpty || !file.existsSync()) continue;
    for (final match in link.allMatches(file.readAsStringSync())) {
      final commit = match[1]!;
      final target = match[2]!;
      commits.putIfAbsent(commit, () => path);
      _ensure(
        RegExp(r'^[0-9a-f]{40}$').hasMatch(commit),
        '$path links $target on "$commit", not on a full commit hash',
      );
      final exists = Process.runSync('git', [
        'cat-file',
        '-e',
        '$commit:$target',
      ]);
      _ensure(
        exists.exitCode == 0,
        '$path links $target, which is not in commit $commit',
      );
    }
  }
  _ensure(
    commits.length <= 1,
    'Raw links name more than one commit: '
    '${commits.entries.map((e) => '${e.key} in ${e.value}').join(', ')}',
  );
}

String _buildReleaseNotes(File changelog, Version version) {
  final content = changelog.readAsStringSync();
  final headerPattern = RegExp(
    '^##\\s+${RegExp.escape(version.toString())}\\b.*',
    multiLine: true,
  );
  final match = headerPattern.firstMatch(content);
  if (match == null) {
    _fail('Missing changelog section for version ${version.toString()}');
  }
  final startIndex = match.end;
  final remaining = content.substring(startIndex);
  final nextHeaderIndex = remaining.indexOf(RegExp('^##\\s+', multiLine: true));
  final section = nextHeaderIndex == -1
      ? remaining
      : remaining.substring(0, nextHeaderIndex);
  final trimmed = _unwrapListItems(section.trim());
  final buffer = StringBuffer(trimmed);
  if (trimmed.isNotEmpty) {
    buffer.write('\n');
  }
  buffer.writeln('Contributors: @josxha');
  return buffer.toString();
}

/// Joins wrapped list items onto a single line, because GitHub releases keep
/// the line breaks of the changelog.
String _unwrapListItems(String content) {
  final listItemPattern = RegExp(r'^\s*([-*+]|\d+\.)\s');
  final continuationPattern = RegExp(r'^\s+\S');
  final lines = <String>[];
  var inCodeBlock = false;
  var inListItem = false;
  for (final line in content.split('\n')) {
    if (line.trimLeft().startsWith('```')) {
      inCodeBlock = !inCodeBlock;
      inListItem = false;
      lines.add(line);
      continue;
    }
    if (inCodeBlock) {
      lines.add(line);
      continue;
    }
    if (inListItem &&
        continuationPattern.hasMatch(line) &&
        !listItemPattern.hasMatch(line)) {
      lines[lines.length - 1] = '${lines.last.trimRight()} ${line.trim()}';
      continue;
    }
    inListItem = listItemPattern.hasMatch(line);
    lines.add(line);
  }
  return lines.join('\n');
}

void _writeGithubMultilineOutput(String key, String value) {
  final outputPath = Platform.environment['GITHUB_OUTPUT'];
  if (outputPath == null || outputPath.isEmpty) {
    return;
  }
  final buffer = StringBuffer()
    ..writeln('$key<<EOF')
    ..writeln(value)
    ..writeln('EOF');
  File(outputPath).writeAsStringSync(buffer.toString(), mode: FileMode.append);
}

void _writeGithubOutput(String key, String value) {
  final outputPath = Platform.environment['GITHUB_OUTPUT'];
  if (outputPath == null || outputPath.isEmpty) {
    return;
  }
  File(outputPath).writeAsStringSync('$key=$value\n', mode: FileMode.append);
}

void _writeReleaseNotes(String path, String content) {
  final file = File(path);
  file.createSync(recursive: true);
  file.writeAsStringSync(content);
}

List<PackageInfo> _collectPackages(Directory root) {
  if (!root.existsSync()) {
    _fail('Missing packages directory: ${root.path}');
  }
  final directories = root.listSync().whereType<Directory>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final packages = <PackageInfo>[];
  for (final directory in directories) {
    final pubspecFile = File('${directory.path}/pubspec.yaml');
    if (!pubspecFile.existsSync()) {
      continue;
    }
    final pubspec = _loadYamlFile(pubspecFile);
    final name = pubspec['name'];
    if (name is! String || name.trim().isEmpty) {
      _fail('Missing package name in ${pubspecFile.path}');
    }
    packages.add(
      PackageInfo(name: name.trim(), directory: directory, pubspec: pubspec),
    );
  }

  if (packages.isEmpty) {
    _fail('No packages found under ${root.path}');
  }

  return packages;
}

Map<String, Object?> _readDependencyMap(YamlMap pubspec, String key) {
  final value = pubspec[key];
  if (value is! YamlMap) {
    return <String, Object?>{};
  }
  return Map<String, Object?>.fromEntries(
    value.entries.map((entry) => MapEntry(entry.key.toString(), entry.value)),
  );
}

PackageInfo _selectReleaseNotesPackage(List<PackageInfo> packages) {
  for (final package in packages) {
    if (package.name == 'maplibre') {
      return package;
    }
  }
  return packages.first;
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
