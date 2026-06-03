import 'package:tvbox/services/playlist_parser.dart';

void main() async {
  final urls = [
    'http://www.饭太硬.com/tv',
    'http://tvbox.王二小放牛娃.top',
    'http://tv.nxog.top/m/',
    'https://raw.githubusercontent.com/fanmingming/live/main/tv/m3u/ipv6.m3u',
  ];

  for (final url in urls) {
    print('Testing PlaylistParser.fetchAndParse with: $url');
    try {
      final channels = await PlaylistParser.fetchAndParse(url);
      print('SUCCESS! Loaded ${channels.length} channels.');
      print('Categories found: ${channels.map((c) => c.category).toSet().toList()}');
      if (channels.isNotEmpty) {
        print('First channel: ${channels.first.name} - ${channels.first.url}\n');
      }
    } catch (e) {
      print('FAILED for $url: $e\n');
    }
  }
}
