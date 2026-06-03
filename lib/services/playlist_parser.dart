import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:punycoder/punycoder.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Channel {
  final String name;
  final String url;
  final String logo;
  final String category;

  Channel({
    required this.name,
    required this.url,
    required this.logo,
    required this.category,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'logo': logo,
        'category': category,
      };

  factory Channel.fromJson(Map<String, dynamic> json) => Channel(
        name: json['name'] as String,
        url: json['url'] as String,
        logo: json['logo'] as String,
        category: json['category'] as String,
      );
}

class PlaylistParser {
  // Built-in fallback channels (focus on Sports and main stations)
  static final List<Channel> defaultChannels = [
    Channel(
      name: 'CCTV-5 体育频道',
      url: 'http://74.91.26.218:82/live/cctv5hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV5.png',
      category: '体育频道',
    ),
    Channel(
      name: 'CCTV-5+ 体育赛事',
      url: 'http://74.91.26.218:82/live/cctv5p.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV5plus.png',
      category: '体育频道',
    ),
    Channel(
      name: '广东体育',
      url: 'http://183.11.239.36:808/hls/2/index.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: '先锋乒羽',
      url: 'http://yima.eu.org/cqq.php?sid=xfpy&s=a48k_zho&Cf.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: '乒乓球·斯诺克 (CCTV-5+)',
      url: 'http://74.91.26.218:82/live/cctv5p.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV5plus.png',
      category: '体育频道',
    ),
    Channel(
      name: 'CCTV-16 奥林匹克',
      url: 'http://74.91.26.218:82/live/cctv16hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV16.png',
      category: '体育频道',
    ),
    Channel(
      name: '五星体育 (上海五星)',
      url: 'http://74.91.26.218:82/live/wxty.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'beIN SPORTS Xtra',
      url: 'http://media4.tripsmarter.com:1935/LiveTV/BTVHD/playlist.m3u8',
      logo: 'https://i.ibb.co/HT49GPmB/XTRA-2.png',
      category: '体育频道',
    ),
    Channel(
      name: 'ESPN8 The Ocho',
      url: 'https://d3b6q2ou5kp8ke.cloudfront.net/ESPNTheOcho.m3u8',
      logo: 'https://images.fubo.tv/channel-config-ui/station-logos/on-dark/espn_8_the_ocho_bw.png',
      category: '体育频道',
    ),
    Channel(
      name: 'CBS Sports Golazo Network',
      url: 'https://lineup.cbsivideo.com/playout/c1ed69db-6b71-4581-a937-a70ab4089f8a/index.m3u8',
      logo: 'https://i.imgur.com/eMjutHS.png',
      category: '体育频道',
    ),
    Channel(
      name: 'ACCDN (ACC Digital Network)',
      url: 'https://raycom-accdn-firetv.amagi.tv/playlist.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'Stadium Sports',
      url: 'https://wurl120sports.global.transmit.live/hls/679a907dce42a042c23ace37/v1/stadium_gracenote/samsung_us/latest/main/hls/playlist.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'FloHockey 24/7',
      url: 'https://amg02278-amg02278c2-flosports-worldwide-9916.playouts.now.amagi.tv/playlist.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'FloRacing 24/7',
      url: 'https://amg02278-amg02278c1-flosports-worldwide-7592.playouts.now.amagi.tv/playlist.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'DraftKings Network',
      url: 'https://wescottcc.piksel.tech/hls/live/2041478/adp/playlist.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'Fight Network',
      url: 'https://jmp2.uk/plu-58e55b14ad8e9c364d55f717.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'Pac-12 Insider',
      url: 'https://pac12-firetv.amagi.tv/playlist.m3u8',
      logo: '',
      category: '体育频道',
    ),
    Channel(
      name: 'CCTV-1 综合',
      url: 'http://74.91.26.218:82/live/cctv1hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV1.png',
      category: '央视频道',
    ),
    Channel(
      name: 'CCTV-3 综艺',
      url: 'http://74.91.26.218:82/live/cctv3hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV3.png',
      category: '央视频道',
    ),
    Channel(
      name: 'CCTV-6 电影',
      url: 'http://74.91.26.218:82/live/cctv6hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV6.png',
      category: '央视频道',
    ),
    Channel(
      name: 'CCTV-8 电视剧',
      url: 'http://74.91.26.218:82/live/cctv8hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV8.png',
      category: '央视频道',
    ),
    Channel(
      name: 'CCTV-13 新闻',
      url: 'http://74.91.26.218:82/live/cctv13hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV13.png',
      category: '央视频道',
    ),
    Channel(
      name: 'CCTV-14 少儿',
      url: 'http://74.91.26.218:82/live/cctv14hd.m3u8',
      logo: 'https://tvg.iptv.icu/logo/CCTV14.png',
      category: '央视频道',
    ),
    Channel(
      name: '湖南卫视',
      url: 'https://iptv.catvod.com/live.php?id=%E6%B9%96%E5%8D%97%E5%8D%AB%E8%A7%86',
      logo: '',
      category: '卫视频道',
    ),
    Channel(
      name: '浙江卫视',
      url: 'https://iptv.catvod.com/live.php?id=%E6%B5%99%E6%B1%9F%E5%8D%AB%E8%A7%86',
      logo: '',
      category: '卫视频道',
    ),
    Channel(
      name: '东方卫视',
      url: 'https://iptv.catvod.com/live.php?id=%E4%B8%9C%E6%96%B9%E5%8D%AB%E8%A7%86',
      logo: '',
      category: '卫视频道',
    ),
    Channel(
      name: '江苏卫视',
      url: 'https://iptv.catvod.com/live.php?id=%E6%B1%9F%E8%8B%8F%E5%8D%AB%E8%A7%86',
      logo: '',
      category: '卫视频道',
    ),
    Channel(
      name: '北京卫视',
      url: 'https://iptv.catvod.com/live.php?id=%E5%8C%97%E4%BA%AC%E5%8D%AB%E8%A7%86',
      logo: '',
      category: '卫视频道',
    ),
    Channel(
      name: '中天新闻台 (台湾)',
      url: 'https://iptv.catvod.com/live.php?id=%E4%B8%AD%E5%A4%A9%E6%96%B0%E9%97%BB',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: 'TVBS Asia (台湾)',
      url: 'http://38.64.72.148/hls/modn/list/4005/playlist.m3u8',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: 'NTD TV (新唐人)',
      url: 'https://live.ntdtv.com/aplive200/playlist.m3u8',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: '民视 FTV (台湾)',
      url: 'https://live.streamingfast.net/osmflivech4.m3u8',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: 'GOOD TV 1 (台湾)',
      url: 'https://live.streamingfast.net/osmflivech1.m3u8',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: 'GOOD TV 2 (台湾)',
      url: 'https://live.streamingfast.net/osmflivech2.m3u8',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: '港台电视 31 (RTHK香港)',
      url: 'https://rthktv31-live.akamaized.net/hls/live/2036818/RTHKTV31/master.m3u8',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: '港台电视 32 (RTHK香港)',
      url: 'https://rthktv32-live.akamaized.net/hls/live/2036819/RTHKTV32/master.m3u8',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: '凤凰中文 (香港)',
      url: 'https://iptv.catvod.com/live.php?id=%E5%87%A4%E5%87%B0%E4%B8%AD%E6%96%87',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: '凤凰资讯 (香港)',
      url: 'https://iptv.catvod.com/live.php?id=%E5%87%A4%E5%87%B0%E8%B5%84%E8%AE%AF',
      logo: '',
      category: '港台频道',
    ),
    Channel(
      name: 'ABC News Live (美国)',
      url: 'https://abcnews-streams.akamaized.net/hls/live/2023560/abcnewshudson1/master_4000.m3u8',
      logo: '',
      category: '国际频道',
    ),
    Channel(
      name: 'Bloomberg TV (美国)',
      url: 'https://www.bloomberg.com/media-manifest/streams/qt.m3u8',
      logo: '',
      category: '国际频道',
    ),
    Channel(
      name: 'NBC News NOW (美国)',
      url: 'https://d1si3n1st4nkgb.cloudfront.net/10502/88896001/hls/master.m3u8?ads.xumo_channelId=88896001',
      logo: '',
      category: '国际频道',
    ),
    Channel(
      name: 'CBC News (加拿大)',
      url: 'https://d2ny9lo79ujali.cloudfront.net/CBC_News_International.m3u8',
      logo: '',
      category: '国际频道',
    ),
    Channel(
      name: 'CityNews Toronto (加拿大)',
      url: 'https://citynewsregional.akamaized.net/hls/live/1024052/Regional_Live_7/master.m3u8',
      logo: '',
      category: '国际频道',
    ),
  ];

  static Future<List<Channel>> fetchAndParse(String url) async {
    if (url.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final localUrl = prefs.getString('local_playlist_url') ?? '';
        final localContent = prefs.getString('local_playlist_content') ?? '';
        
        if (localUrl.isNotEmpty) {
          print('Fetching local default playlist from auto-sync URL: $localUrl');
          try {
            final convertedUrl = _convertIdnToPunycode(localUrl);
            final response = await _getWithHeaders(
              convertedUrl,
              headers: {
                'User-Agent': 'okhttp/3.15.2',
              },
            ).timeout(const Duration(seconds: 8));
            
            if (response.statusCode == 200) {
              final content = _decryptOrDecodeIfNeeded(response.bodyBytes);
              final channels = await _parseRawContent(content);
              if (channels.isNotEmpty) {
                // Cache it successfully
                await prefs.setString('local_playlist_content', content);
                print('Local default playlist successfully updated from URL and cached.');
                return channels;
              }
            }
          } catch (e) {
            print('Error fetching local default playlist: $e');
          }
        }
        if (localContent.isNotEmpty) {
          final channels = await _parseRawContent(localContent);
          if (channels.isNotEmpty) {
            return channels;
          }
        }
      } catch (e) {
        print('Error reading local default playlist preferences: $e');
      }
      print('Falling back to built-in default channels.');
      return defaultChannels;
    }

    final convertedUrl = _convertIdnToPunycode(url);
    print('Fetching playlist from: $convertedUrl');

    try {
      final response = await _getWithHeaders(
        convertedUrl,
        headers: {
          'User-Agent': 'okhttp/3.15.2',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        throw HttpException('HTTP Error: ${response.statusCode}');
      }

      final content = _decryptOrDecodeIfNeeded(response.bodyBytes);
      final channels = await _parseRawContent(content);

      if (channels.isNotEmpty) {
        return channels;
      } else {
        throw const FormatException('无法解析有效的频道列表。内容格式不正确或列表为空。');
      }
    } catch (e) {
      print('Error fetching or parsing playlist: $e');
      rethrow;
    }
  }

  static Future<http.Response> _getWithHeaders(String url, {Map<String, String>? headers}) async {
    return await http.get(Uri.parse(url), headers: headers);
  }

  static String _convertIdnToPunycode(String url) {
    try {
      final uri = Uri.parse(url);
      final host = uri.host;
      if (host.isEmpty) return url;
      
      final decodedHost = Uri.decodeComponent(host);
      final punyHost = domainToAscii(decodedHost);
      return uri.replace(host: punyHost).toString();
    } catch (e) {
      return url;
    }
  }


  static String _decryptOrDecodeIfNeeded(Uint8List bytes) {
    try {
      final decoded = utf8.decode(bytes);
      final cleaned = decoded.trim().replaceAll('\r', '').replaceAll('\n', '');
      if (cleaned.length % 4 == 0 && RegExp(r'^[A-Za-z0-9+/=]+$').hasMatch(cleaned)) {
        try {
          return utf8.decode(base64.decode(cleaned));
        } catch (e) {
          // ignore
        }
      }
      return decoded;
    } catch (e) {
      return String.fromCharCodes(bytes);
    }
  }

  static Future<List<Channel>> _parseRawContent(String content) async {
    if (content.contains('#EXTINF:')) {
      return _parseM3U(content);
    } else if (content.contains('#genre#') || content.contains(',')) {
      return _parseTXT(content);
    }
    return [];
  }

  static List<Channel> _parseM3U(String content) {
    final List<Channel> channels = [];
    final lines = LineSplitter.split(content).toList();
    
    String currentCategory = '其他频道';
    String currentLogo = '';
    String currentName = '';
    
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      
      if (line.startsWith('#EXTINF:')) {
        currentCategory = _parseAttribute(line, 'group-title') ?? '其他频道';
        currentLogo = _parseAttribute(line, 'tvg-logo') ?? '';
        
        final commaIndex = line.lastIndexOf(',');
        if (commaIndex != -1) {
          currentName = line.substring(commaIndex + 1).trim();
        } else {
          currentName = _parseAttribute(line, 'tvg-name') ?? '未知频道';
        }
      } else if (!line.startsWith('#') && line.startsWith('http')) {
        if (currentName.isNotEmpty) {
          channels.add(Channel(
            name: currentName,
            url: line,
            logo: currentLogo,
            category: currentCategory,
          ));
          currentName = '';
          currentLogo = '';
        }
      }
    }
    
    return channels;
  }

  static List<Channel> _parseTXT(String content) {
    final List<Channel> channels = [];
    final lines = LineSplitter.split(content).toList();
    
    String currentCategory = '其它频道';
    
    for (var line in lines) {
      line = line.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      
      if (line.contains(',#genre#')) {
        currentCategory = line.split(',')[0].trim();
      } else if (line.contains(',')) {
        final parts = line.split(',');
        if (parts.length >= 2) {
          final name = parts[0].trim();
          final url = parts[1].trim();
          if (url.startsWith('http')) {
            channels.add(Channel(
              name: name,
              url: url,
              logo: '',
              category: currentCategory,
            ));
          }
        }
      }
    }
    
    return channels;
  }

  static String? _parseAttribute(String line, String attribute) {
    final pattern = '$attribute="([^"]+)"';
    final regExp = RegExp(pattern, caseSensitive: false);
    final match = regExp.firstMatch(line);
    return match?.group(1);
  }
}
