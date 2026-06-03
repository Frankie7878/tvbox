import 'dart:convert';
import 'package:http/http.dart' as http;

void main() async {
  final url = 'http://www.xn--sss604efuw.com/tv';
  try {
    final response = await http.get(Uri.parse(url), headers: {'User-Agent': 'okhttp/3.15.2'});
    // Find '**' (0x2A, 0x2A) in bytes
    final bytes = response.bodyBytes;
    int separatorIndex = -1;
    for (int i = 0; i < bytes.length - 1; i++) {
      if (bytes[i] == 0x2A && bytes[i + 1] == 0x2A) {
        separatorIndex = i;
        break;
      }
    }
    if (separatorIndex != -1) {
      final base64Bytes = bytes.sublist(separatorIndex + 2);
      final base64Str = utf8.decode(base64Bytes).trim();
      final decodedBytes = base64.decode(base64Str);
      final jsonText = utf8.decode(decodedBytes);
      print('Length: ${jsonText.length}');
      // Print first 1000 characters
      print(jsonText.substring(0, jsonText.length > 2000 ? 2000 : jsonText.length));
    } else {
      print('No ** separator found');
    }
  } catch (e) {
    print('Error: $e');
  }
}
