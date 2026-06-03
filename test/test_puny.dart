import 'package:punycoder/punycoder.dart';

void main() {
  final url1 = 'http://www.饭太硬.com/tv';
  final url2 = 'http://tvbox.王二小放牛娃.top';
  
  print('domainToAscii(www.饭太硬.com) -> ${domainToAscii('www.饭太硬.com')}');
  print('domainToAscii(tvbox.王二小放牛娃.top) -> ${domainToAscii('tvbox.王二小放牛娃.top')}');
  
  // Let's see what happens if we parse uri first:
  final uri = Uri.parse(url1);
  print('uri.host -> ${uri.host}');
  
  // Can we decode it?
  final decodedHost = Uri.decodeComponent(uri.host);
  print('decodedHost -> $decodedHost');
  print('domainToAscii(decodedHost) -> ${domainToAscii(decodedHost)}');
}
