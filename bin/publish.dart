// Builds the game and publishes it to the private test game.
// Usage: dart run -r bin/publish.dart
// The key is read from the macOS keychain entry "roblox-open-cloud".
import 'dart:convert';
import 'dart:io';

const universe = '10795071842';
const place = '95977975774691';

Future<void> main() async {
  final root = File.fromUri(Platform.script).parent.parent.path;
  final output = '$root/build/killtape.rbxl';
  await run('lune', ['run', 'tests/levels'], root);
  await run('selene', ['src'], root);
  await Directory('$root/build').create();
  await run('rojo', ['build', '-o', output], root);

  final key = (await run(
    'security',
    ['find-generic-password', '-a', Platform.environment['USER']!, '-s', 'roblox-open-cloud', '-w'],
    root,
  ))
      .trim();
  final client = HttpClient();
  try {
    final version = await post(
      client,
      'https://apis.roblox.com/universes/v1/$universe/places/$place/versions?versionType=Published',
      key,
      ContentType.binary,
      await File(output).readAsBytes(),
    );
    print('Published: $version');
    // Running servers keep the old version until they restart.
    await post(
      client,
      'https://apis.roblox.com/cloud/v2/universes/$universe:restartServers',
      key,
      ContentType.json,
      utf8.encode('{}'),
    );
    print('Servers restarted. Play: https://www.roblox.com/games/$place');
  } finally {
    client.close();
  }
}

Future<String> run(String command, List<String> arguments, String root) async {
  final result = await Process.run(command, arguments, workingDirectory: root);
  if (result.exitCode != 0) {
    // Output of the keychain tool is never printed.
    final detail = command == 'security' ? 'No key stored in the keychain.' : '${result.stdout}${result.stderr}';
    stderr.writeln('$command failed. $detail');
    exit(1);
  }
  return result.stdout as String;
}

Future<String> post(HttpClient client, String url, String key, ContentType type, List<int> body) async {
  final request = await client.postUrl(Uri.parse(url));
  request.headers
    ..set('x-api-key', key)
    ..contentType = type;
  request.contentLength = body.length;
  request.add(body);
  final response = await request.close();
  final text = await response.transform(utf8.decoder).join();
  if (response.statusCode >= 300) {
    stderr.writeln('Roblox answered ${response.statusCode}: $text');
    exit(1);
  }
  return text;
}
