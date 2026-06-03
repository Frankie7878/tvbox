import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/playlist_parser.dart';
import '../services/remote_server.dart';
import '../widgets/tv_focusable.dart';
import 'tv_player.dart';
import 'tv_settings.dart';

class TvHomeScreen extends StatefulWidget {
  const TvHomeScreen({super.key});

  @override
  State<TvHomeScreen> createState() => _TvHomeScreenState();
}

class _TvHomeScreenState extends State<TvHomeScreen> {
  // Playlist variables
  String _playlistUrl = '';
  List<Channel> _allChannels = [];
  Map<String, List<Channel>> _categories = {};
  List<String> _categoryNames = [];
  String _selectedCategory = '';
  List<Channel> _filteredChannels = [];

  // Favorites
  List<String> _favoriteUrls = [];
  List<Channel> _favoriteChannels = [];

  // Server state
  RemoteConfigServer? _configServer;

  // View state
  bool _isLoading = true;
  bool _hasError = false;

  // D-pad focus nodes
  final FocusNode _settingsButtonFocus = FocusNode();
  final List<FocusNode> _categoryFocusNodes = [];
  final List<FocusNode> _channelFocusNodes = [];
  int _lastFocusedCategoryIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadConfigAndPlaylist();
    _startRemoteServer();
  }

  @override
  void dispose() {
    _configServer?.stop();
    _settingsButtonFocus.dispose();
    for (var node in _categoryFocusNodes) {
      node.dispose();
    }
    for (var node in _channelFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _startRemoteServer() {
    _configServer = RemoteConfigServer(
      onUrlReceived: (pushedUrl) {
        // Callback when a user pushes a configuration from PC/Mobile
        if (mounted) {
          setState(() {
            _playlistUrl = pushedUrl;
          });
          _loadConfigAndPlaylist(forceUrl: pushedUrl);
        }
      },
    );
    _configServer!.start();
  }

  Future<void> _loadConfigAndPlaylist({String? forceUrl}) async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    final prefs = await SharedPreferences.getInstance();
    _playlistUrl = forceUrl ?? prefs.getString('playlist_url') ?? '';
    _favoriteUrls = prefs.getStringList('favorite_urls') ?? [];
    final favJsons = prefs.getStringList('favorite_channels_json') ?? [];
    _favoriteChannels = favJsons.map((jsonStr) {
      try {
        return Channel.fromJson(jsonDecode(jsonStr));
      } catch (e) {
        print('Error decoding favorite channel: $e');
        return null;
      }
    }).whereType<Channel>().toList();

    try {
      final channels = await PlaylistParser.fetchAndParse(_playlistUrl);
      _allChannels = channels;

      // Group by Category
      _categories.clear();
      for (var channel in channels) {
        _categories.putIfAbsent(channel.category, () => []).add(channel);
      }

      _categoryNames = _categories.keys.toList();

      // Ensure "我的收藏" (Favorites) category is added if there are favorites
      _updateFavoritesCategory();

      // Initialize Focus Nodes for Categories
      for (var node in _categoryFocusNodes) {
        node.dispose();
      }
      _categoryFocusNodes.clear();
      for (int i = 0; i < _categoryNames.length; i++) {
        _categoryFocusNodes.add(FocusNode());
      }

      // Default Category Selection
      int targetFocusIndex = 0;
      if (_categoryNames.isNotEmpty) {
        // Prioritize "体育频道" if available, else pick first one
        if (_categoryNames.contains('体育频道')) {
          _selectedCategory = '体育频道';
          targetFocusIndex = _categoryNames.indexOf('体育频道');
        } else {
          _selectedCategory = _categoryNames.first;
          targetFocusIndex = 0;
        }
        _lastFocusedCategoryIndex = targetFocusIndex;
        _updateFilteredChannels();
      } else {
        _selectedCategory = '';
        _filteredChannels = [];
      }

      setState(() {
        _isLoading = false;
      });

      // Request focus on the selected category after rendering
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_categoryFocusNodes.isNotEmpty && targetFocusIndex < _categoryFocusNodes.length) {
          _categoryFocusNodes[targetFocusIndex].requestFocus();
        }
      });
    } catch (e) {
      print('Load playlist error: $e');
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  void _updateFavoritesCategory() {
    // Remove old favorites category name if existed
    _categoryNames.remove('我的收藏');
    _categories.remove('我的收藏');

    if (_favoriteChannels.isNotEmpty) {
      _categories['我的收藏'] = _favoriteChannels;
      // Add favorites to the top of categories
      _categoryNames.insert(0, '我的收藏');
    }
  }

  void _updateFilteredChannels() {
    _filteredChannels = _categories[_selectedCategory] ?? [];
    
    // Dispose previous grid nodes
    for (var node in _channelFocusNodes) {
      node.dispose();
    }
    _channelFocusNodes.clear();
    
    // Create new grid nodes
    for (int i = 0; i < _filteredChannels.length; i++) {
      _channelFocusNodes.add(FocusNode());
    }
  }

  Future<void> _toggleFavorite(Channel channel) async {
    final prefs = await SharedPreferences.getInstance();
    
    final index = _favoriteChannels.indexWhere((c) => c.url == channel.url);
    if (index != -1) {
      _favoriteChannels.removeAt(index);
      _favoriteUrls.remove(channel.url);
    } else {
      _favoriteChannels.add(channel);
      _favoriteUrls.add(channel.url);
    }
    
    await prefs.setStringList('favorite_urls', _favoriteUrls);
    final favJsons = _favoriteChannels.map((c) => jsonEncode(c.toJson())).toList();
    await prefs.setStringList('favorite_channels_json', favJsons);
    
    setState(() {
      _updateFavoritesCategory();
      // If we deleted the last favorite while viewing Favorites category, switch category
      if (_selectedCategory == '我的收藏' && (_categories['我的收藏'] ?? []).isEmpty) {
        _selectedCategory = _categoryNames.isNotEmpty ? _categoryNames.first : '';
      }
      _updateFilteredChannels();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final skyBlue = const Color(0xFF0EA5E9);

    return Scaffold(
      backgroundColor: const Color(0xFF0B1329), // Deep rich space dark blue
      body: Row(
        children: [
          // ================= LEFT NAV PANEL =================
          Container(
            width: 200,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A).withOpacity(0.9),
              border: Border(right: BorderSide(color: Colors.white.withOpacity(0.03), width: 1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // App Logo Title
                Padding(
                  padding: const EdgeInsets.only(left: 20.0, top: 35.0, bottom: 25.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.tv, color: skyBlue, size: 28),
                          const SizedBox(width: 10),
                          const Text(
                            'TVBox',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '极简天蓝版',
                        style: TextStyle(
                          color: skyBlue.withOpacity(0.8),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

                // Category List
                Expanded(
                  child: _isLoading || _categoryNames.isEmpty
                      ? const SizedBox.shrink()
                      : ListView.builder(
                          itemCount: _categoryNames.length,
                          itemBuilder: (context, index) {
                            final name = _categoryNames[index];
                            final isSelected = name == _selectedCategory;
                            final isFav = name == '我的收藏';

                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                              child: TvFocusable(
                                focusNode: _categoryFocusNodes[index],
                                autofocus: index == 0,
                                onKeyEvent: (node, event) {
                                  final isKeyDown = event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent');
                                  if (!isKeyDown) return KeyEventResult.ignored;

                                  if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                                    if (_channelFocusNodes.isNotEmpty) {
                                      _channelFocusNodes[0].requestFocus();
                                      return KeyEventResult.handled;
                                    }
                                  }
                                  return KeyEventResult.ignored;
                                },
                                onTap: () {
                                  setState(() {
                                    _selectedCategory = name;
                                    _lastFocusedCategoryIndex = index;
                                    _updateFilteredChannels();
                                  });
                                },
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? skyBlue.withOpacity(0.15)
                                          : Colors.transparent,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          isFav ? Icons.favorite : Icons.circle_outlined,
                                          color: isSelected ? skyBlue : Colors.white60,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: isSelected ? Colors.white : Colors.white70,
                                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                        ),
                ),

                // Settings Button at the bottom
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: TvFocusable(
                    focusNode: _settingsButtonFocus,
                    onKeyEvent: (node, event) {
                      final isKeyDown = event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent');
                      if (!isKeyDown) return KeyEventResult.ignored;

                      if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                        if (_channelFocusNodes.isNotEmpty) {
                          _channelFocusNodes[0].requestFocus();
                          return KeyEventResult.handled;
                        }
                      }
                      return KeyEventResult.ignored;
                    },
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => TvSettingsScreen(
                            currentUrl: _playlistUrl,
                            onConfigUpdated: _loadConfigAndPlaylist,
                          ),
                        ),
                      );
                    },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          border: Border.all(color: Colors.white.withOpacity(0.05)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.settings, color: skyBlue, size: 18),
                            const SizedBox(width: 8),
                            const Text(
                              '配置设置',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // ================= RIGHT CONTENT GRID =================
          Expanded(
            child: _isLoading
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: skyBlue),
                        const SizedBox(height: 16),
                        const Text('加载直播源中，请稍候...', style: TextStyle(color: Colors.white70, fontSize: 14)),
                      ],
                    ),
                  )
                : _hasError
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline, color: Colors.redAccent, size: 50),
                            const SizedBox(height: 16),
                            const Text('解析接口失败，请检查配置。', style: TextStyle(color: Colors.white70, fontSize: 16)),
                            const SizedBox(height: 20),
                            TvFocusable(
                              onTap: _loadConfigAndPlaylist,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                color: skyBlue,
                                child: const Text('重试加载', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            )
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top Category Info Header
                          Padding(
                            padding: const EdgeInsets.only(left: 30.0, top: 35.0, right: 30.0, bottom: 20.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '$_selectedCategory (${_filteredChannels.length} 个频道)',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (_playlistUrl.isNotEmpty)
                                  Text(
                                    '当前源: ${_playlistUrl.length > 30 ? "...${_playlistUrl.substring(_playlistUrl.length - 28)}" : _playlistUrl}',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.4),
                                      fontSize: 12,
                                    ),
                                  )
                                else
                                  Text(
                                    '当前源: 本地体育内置源',
                                    style: TextStyle(
                                      color: skyBlue.withOpacity(0.8),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          // Grid channels
                          Expanded(
                            child: _filteredChannels.isEmpty
                                ? const Center(
                                    child: Text('当前分类没有频道', style: TextStyle(color: Colors.white54)),
                                  )
                                : GridView.builder(
                                    padding: const EdgeInsets.only(left: 30.0, right: 30.0, bottom: 30.0),
                                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 4,
                                      childAspectRatio: 1.4,
                                      crossAxisSpacing: 20,
                                      mainAxisSpacing: 20,
                                    ),
                                    itemCount: _filteredChannels.length,
                                    itemBuilder: (context, index) {
                                      final channel = _filteredChannels[index];
                                      final isFavorited = _favoriteUrls.contains(channel.url);

                                      return TvFocusable(
                                        focusNode: _channelFocusNodes[index],
                                        onKeyEvent: (node, event) {
                                          final isKeyDown = event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent');
                                          if (!isKeyDown) return KeyEventResult.ignored;

                                          // Allow D-pad left on first column to focus category menu
                                          if (event.logicalKey == LogicalKeyboardKey.arrowLeft && index % 4 == 0) {
                                            _categoryFocusNodes[_lastFocusedCategoryIndex].requestFocus();
                                            return KeyEventResult.handled;
                                          }
                                          return KeyEventResult.ignored;
                                        },
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (context) => TvPlayerScreen(
                                                playlist: _filteredChannels,
                                                initialIndex: index,
                                                onFavoriteToggled: _toggleFavorite,
                                                favoriteUrls: _favoriteUrls,
                                              ),
                                            ),
                                          );
                                        },
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF1E293B).withOpacity(0.6),
                                              border: Border.all(color: Colors.white.withOpacity(0.04)),
                                            ),
                                            child: Stack(
                                              children: [
                                                // Channel details center
                                                Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                    children: [
                                                      // Logo or Initials placeholder
                                                      Row(
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        children: [
                                                          Container(
                                                            width: 32,
                                                            height: 32,
                                                            alignment: Alignment.center,
                                                            decoration: BoxDecoration(
                                                              color: skyBlue.withOpacity(0.15),
                                                              shape: BoxShape.circle,
                                                            ),
                                                            child: Text(
                                                              channel.name.substring(0, 1),
                                                              style: TextStyle(
                                                                color: skyBlue,
                                                                fontWeight: FontWeight.bold,
                                                                fontSize: 14,
                                                              ),
                                                            ),
                                                          ),
                                                          // Play icon hint
                                                          Icon(
                                                            Icons.play_circle_outline,
                                                            color: Colors.white.withOpacity(0.15),
                                                            size: 20,
                                                          ),
                                                        ],
                                                      ),
                                                      // Title
                                                      Text(
                                                        channel.name,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight: FontWeight.bold,
                                                          fontSize: 14,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                
                                                // Favorite overlay icon button (Top-right corner)
                                                Positioned(
                                                  top: 4,
                                                  right: 4,
                                                  child: GestureDetector(
                                                    onTap: () => _toggleFavorite(channel),
                                                    child: Container(
                                                      padding: const EdgeInsets.all(6),
                                                      color: Colors.transparent,
                                                      child: Icon(
                                                        isFavorited ? Icons.favorite : Icons.favorite_border,
                                                        color: isFavorited ? Colors.redAccent : Colors.white.withOpacity(0.2),
                                                        size: 16,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                    },
                                  ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
