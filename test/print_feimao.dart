import 'package:http/http.dart' as http;

void main() async {
  final urls = [
    'http://xn--z7x900a.com/',
    'http://xn--z7x900a.live/',
    'http://xn--z7x900a.love/',
  ];
  for (final url in urls) {
    print('Fetching $url...');
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': 'okhttp/3.15.2',
        },
      );
      print('Status: ${response.statusCode}');
      print('Body length: ${response.bodyBytes.length}');
      if (response.bodyBytes.isNotEmpty) {
        final snippet = response.body;
        print('Snippet: ${snippet.substring(0, snippet.length > 200 ? 200 : snippet.length)}');
      }
    } catch (e) {
      print('Error: $e');
    }
    print('---');
  }
}
