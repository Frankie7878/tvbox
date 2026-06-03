import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/tv_focusable.dart';

class TvSettingsScreen extends StatefulWidget {
  final String currentUrl;
  final VoidCallback onConfigUpdated;

  const TvSettingsScreen({
    super.key,
    required this.currentUrl,
    required this.onConfigUpdated,
  });

  @override
  State<TvSettingsScreen> createState() => _TvSettingsScreenState();
}

class _TvSettingsScreenState extends State<TvSettingsScreen> {
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final FocusNode _btnFocus = FocusNode();
  final FocusNode _backFocus = FocusNode();
  final FocusNode _exportBtnFocus = FocusNode();
  String _localIp = 'Loading...';
  String _serverUrl = 'Loading...';

  final List<Map<String, String>> _presets = [
    {
      'name': '本地内置默认源 (内置体育/央视)',
      'url': ''
    },
    {
      'name': 'IPTV-API 本地源 (M3U)',
      'url': 'http://192.168.1.19:9979/m3u'
    },
    {
      'name': '饭太硬 (中文/多仓)',
      'url': 'http://www.饭太硬.com/tv'
    },
    {
      'name': '王二小 (多仓)',
      'url': 'http://tvbox.王二小放牛娃.top'
    },
    {
      'name': '欧歌 (多仓)',
      'url': 'http://tv.nxog.top/m/'
    },
    {
      'name': 'IPTV 国际体育源 (M3U)',
      'url': 'https://iptv-org.github.io/iptv/categories/sports.m3u'
    },
    {
      'name': 'IPTV 国际新闻源 (M3U)',
      'url': 'https://iptv-org.github.io/iptv/categories/news.m3u'
    },
    {
      'name': 'IPTV 全球综合源 (M3U)',
      'url': 'https://iptv-org.github.io/iptv/index.m3u'
    },
  ];

  @override
  void initState() {
    super.initState();
    _urlController.text = widget.currentUrl;
    _fetchLocalIp();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _inputFocus.dispose();
    _btnFocus.dispose();
    _backFocus.dispose();
    _exportBtnFocus.dispose();
    super.dispose();
  }

  Future<void> _fetchLocalIp() async {
    String ip = '127.0.0.1';
    try {
      final info = NetworkInfo();
      String? wifiIp = await info.getWifiIP();
      if (wifiIp != null && wifiIp.isNotEmpty && wifiIp != '0.0.0.0') {
        ip = wifiIp;
      } else {
        // Fallback to searching network interfaces (especially for wired TV Ethernet)
        final interfaces = await NetworkInterface.list();
        for (var interface in interfaces) {
          for (var addr in interface.addresses) {
            if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
              ip = addr.address;
              break;
            }
          }
        }
      }
    } catch (e) {
      print('Error finding local IP: $e');
    }

    if (mounted) {
      setState(() {
        _localIp = ip;
        _serverUrl = 'http://$_localIp:9978';
      });
    }
  }

  Future<void> _saveConfig(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('playlist_url', url);
    if (url.isEmpty) {
      await prefs.setString('local_playlist_url', '');
      await prefs.setString('local_playlist_content', '');
    }
    widget.onConfigUpdated();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('配置已保存！'),
          backgroundColor: const Color(0xFF0EA5E9),
          behavior: SnackBarBehavior.floating,
          width: 300,
        ),
      );
    }
  }

  Future<void> _showExportDialog() async {
    final prefs = await SharedPreferences.getInstance();
    final favJsons = prefs.getStringList('favorite_channels_json') ?? [];
    
    if (!mounted) return;

    if (favJsons.isEmpty) {
      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('导出收藏', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            content: const Text('你当前没有任何收藏的频道！请在播放界面或频道列表中收藏频道后再进行导出。', style: TextStyle(color: Colors.white70)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('确定', style: TextStyle(color: Color(0xFF0EA5E9))),
              ),
            ],
          );
        },
      );
      return;
    }

    // Format favorites to M3U
    final buffer = StringBuffer();
    buffer.writeln('#EXTM3U');
    for (var jsonStr in favJsons) {
      try {
        final data = jsonDecode(jsonStr);
        final name = data['name'] as String? ?? '';
        final url = data['url'] as String? ?? '';
        final logo = data['logo'] as String? ?? '';
        final category = data['category'] as String? ?? '';
        buffer.writeln('#EXTINF:-1 tvg-logo="$logo" group-title="$category",$name');
        buffer.writeln(url);
      } catch (e) {
        print('Error parsing favorite for export: $e');
      }
    }
    final m3uContent = buffer.toString();

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Container(
            width: MediaQuery.of(context).size.width * 0.7,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '导出收藏频道 (M3U 格式)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '已成功生成收藏列表 (${favJsons.length} 个频道)。你可以复制以下内容，或在局域网内通过浏览器访问下载：',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  '局域网下载地址: $_serverUrl/api/export_favorites',
                  style: const TextStyle(color: Color(0xFF10B981), fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 15),
                // Text Area showing M3U code
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withOpacity(0.1)),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        m3uContent,
                        style: const TextStyle(
                          color: Color(0xFF34D399),
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TvFocusable(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: m3uContent));
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('已复制 m3u 内容到剪贴板！'),
                            backgroundColor: Color(0xFF10B981),
                            behavior: SnackBarBehavior.floating,
                            width: 250,
                          ),
                        );
                      },
                      borderRadius: 8.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        color: const Color(0xFF10B981),
                        child: const Text(
                          '复制到剪贴板',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    TvFocusable(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: 8.0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        color: Colors.white.withOpacity(0.1),
                        child: const Text(
                          '关闭',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final skyBlue = const Color(0xFF0EA5E9);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Dark slate
      body: Stack(
        children: [
          // Background subtle decoration
          Positioned(
            right: -100,
            top: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: skyBlue.withOpacity(0.08),
                    blurRadius: 100,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),
          
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40.0, vertical: 30.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with back button
                Row(
                  children: [
                    TvFocusable(
                      focusNode: _backFocus,
                      autofocus: true,
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        color: Colors.white.withOpacity(0.05),
                        child: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Text(
                      'TVBox 配置设置',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                
                // Content splits into 3 panels
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Panel 1: Mobile/PC Push (Scan QR / Visit IP)
                      Expanded(
                        flex: 4,
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B).withOpacity(0.6),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.05)),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // QR Code
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: _serverUrl.startsWith('http://Loading')
                                    ? const SizedBox(
                                        width: 120,
                                        height: 120,
                                        child: Center(child: CircularProgressIndicator()),
                                      )
                                    : QrImageView(
                                        data: _serverUrl,
                                        version: QrVersions.auto,
                                        size: 120.0,
                                      ),
                              ),
                              const SizedBox(height: 15),
                              // IP Instructions
                              Text(
                                '方法 A：扫码或浏览器推送',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '手机/电脑访问以下地址：',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.7),
                                  fontSize: 12,
                                  height: 1.3,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              SelectableText(
                                _serverUrl,
                                style: TextStyle(
                                  color: skyBlue,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      
                      // Panel 2: Recommended Preset Links
                      Expanded(
                        flex: 4,
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B).withOpacity(0.6),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.05)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '方法 B：快捷推荐源 (遥控器直选)',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Expanded(
                                child: ListView.builder(
                                  itemCount: _presets.length,
                                  itemBuilder: (context, index) {
                                    final preset = _presets[index];
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 8.0),
                                      child: TvFocusable(
                                        onTap: () {
                                          _urlController.text = preset['url']!;
                                          _saveConfig(preset['url']!);
                                        },
                                        borderRadius: 8.0,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 10),
                                          color: Colors.white.withOpacity(0.05),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      preset['name']!,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      preset['url']!,
                                                      style: TextStyle(
                                                        color: Colors.white.withOpacity(0.5),
                                                        fontSize: 10,
                                                      ),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Icon(
                                                Icons.chevron_right,
                                                color: skyBlue,
                                                size: 16,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      
                      // Panel 3: Manual Link Input
                      Expanded(
                        flex: 4,
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E293B).withOpacity(0.6),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white.withOpacity(0.05)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                '方法 C：遥控器手动输入',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              // Text Field Focus Node
                              Focus(
                                focusNode: _inputFocus,
                                onKeyEvent: (node, event) {
                                  if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowDown) {
                                    _btnFocus.requestFocus();
                                    return KeyEventResult.handled;
                                  }
                                  return KeyEventResult.ignored;
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: _inputFocus.hasFocus ? skyBlue : Colors.white.withOpacity(0.1),
                                      width: 2,
                                    ),
                                  ),
                                  child: TextField(
                                    controller: _urlController,
                                    style: const TextStyle(color: Colors.white, fontSize: 13),
                                    decoration: InputDecoration(
                                      hintText: '输入配置接口 URL 地址',
                                      hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 15),
                              
                              // Confirm Button
                              TvFocusable(
                                focusNode: _btnFocus,
                                onTap: () => _saveConfig(_urlController.text.trim()),
                                borderRadius: 12.0,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [skyBlue, const Color(0xFF0284c7)],
                                    ),
                                  ),
                                  child: const Text(
                                    '确定并加载',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 15),
                              
                              // Export Button
                              TvFocusable(
                                focusNode: _exportBtnFocus,
                                onTap: _showExportDialog,
                                borderRadius: 12.0,
                                glowColor: const Color(0xFF10B981),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [Color(0xFF10B981), Color(0xFF059669)],
                                    ),
                                  ),
                                  child: const Text(
                                    '导出收藏为 M3U',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
