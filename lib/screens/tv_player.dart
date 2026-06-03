import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/playlist_parser.dart';
import '../widgets/tv_focusable.dart';

class TvPlayerScreen extends StatefulWidget {
  final List<Channel> playlist;
  final int initialIndex;
  final Function(Channel) onFavoriteToggled;
  final List<String> favoriteUrls;

  const TvPlayerScreen({
    super.key,
    required this.playlist,
    required this.initialIndex,
    required this.onFavoriteToggled,
    required this.favoriteUrls,
  });

  @override
  State<TvPlayerScreen> createState() => _TvPlayerScreenState();
}

class _TvPlayerScreenState extends State<TvPlayerScreen> {
  VideoPlayerController? _controller;
  late int _currentIndex;
  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  
  // OSD Overlays
  bool _showOsd = false;
  bool _showSidebar = false;
  Timer? _osdTimer;
  Timer? _sidebarTimer;

  // D-pad focus nodes
  final FocusNode _mainPlayerFocus = FocusNode();
  final List<FocusNode> _sidebarFocusNodes = [];
  final ScrollController _sidebarScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _currentIndex = widget.initialIndex;
    _initializeSidebarFocusNodes();
    _playChannel(widget.playlist[_currentIndex]);
  }

  void _toggleFavoriteCurrent() {
    if (widget.playlist.isEmpty) return;
    final currentChannel = widget.playlist[_currentIndex];
    widget.onFavoriteToggled(currentChannel);
    setState(() {}); // Rebuild to update favorite status icons
  }

  void _initializeSidebarFocusNodes() {
    // Dispose old nodes
    for (var node in _sidebarFocusNodes) {
      node.dispose();
    }
    _sidebarFocusNodes.clear();
    
    // Create new nodes
    for (int i = 0; i < widget.playlist.length; i++) {
      _sidebarFocusNodes.add(FocusNode());
    }
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _osdTimer?.cancel();
    _sidebarTimer?.cancel();
    _controller?.dispose();
    _mainPlayerFocus.dispose();
    for (var node in _sidebarFocusNodes) {
      node.dispose();
    }
    _sidebarScrollController.dispose();
    super.dispose();
  }

  Future<void> _playChannel(Channel channel) async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _showSidebar = false;
    });

    if (_controller != null) {
      await _controller!.pause();
      await _controller!.dispose();
      _controller = null;
    }

    try {
      final uri = Uri.parse(channel.url);
      final lowercaseUrl = channel.url.toLowerCase();
      // Most IPTV URLs are HLS unless they explicitly target progressive files.
      // Dynamic PHP streams, URLs without file extensions, and redirection links
      // are also almost always HLS streams.
      final isProgressive = lowercaseUrl.contains('.mp4') ||
                            lowercaseUrl.contains('.mkv') ||
                            lowercaseUrl.contains('.flv') ||
                            lowercaseUrl.contains('.webm') ||
                            lowercaseUrl.contains('.mp3') ||
                            lowercaseUrl.contains('youtube_stream') ||
                            lowercaseUrl.contains(':9988/stream') ||
                            (lowercaseUrl.contains('.ts') && !lowercaseUrl.contains('.m3u8'));
      final isHls = !isProgressive;

      // In newer video_player, networkUrl is preferred
      _controller = VideoPlayerController.networkUrl(
        uri,
        formatHint: isHls ? VideoFormat.hls : VideoFormat.other,
        httpHeaders: const {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36',
        },
      );

      await _controller!.initialize();
      if (!mounted) return;
      
      await _controller!.play();
      _controller!.addListener(_playerListener);

      setState(() {
        _isLoading = false;
      });
      _triggerOsd();
    } catch (e) {
      print('Video player playback error: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
          _errorMessage = e.toString();
        });
        _triggerOsd();
      }
    }
  }

  void _playerListener() {
    if (_controller == null) return;
    if (_controller!.value.hasError) {
      if (mounted && !_hasError) {
        setState(() {
          _hasError = true;
          _errorMessage = _controller!.value.errorDescription ?? '未知播放错误';
        });
        _triggerOsd();
      }
    }
  }

  void _triggerOsd() {
    setState(() {
      _showOsd = true;
    });
    _osdTimer?.cancel();
    _osdTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && !_showSidebar) {
        setState(() {
          _showOsd = false;
        });
      }
    });
  }

  void _toggleOsdTouch() {
    if (_showSidebar) {
      _hideSidebarMenu();
      return;
    }
    if (_showOsd) {
      setState(() {
        _showOsd = false;
      });
      _osdTimer?.cancel();
    } else {
      _triggerOsd();
    }
  }

  void _showSidebarMenu() {
    setState(() {
      _showSidebar = true;
      _showOsd = true;
    });
    _osdTimer?.cancel();
    _sidebarTimer?.cancel();

    // Focus the current playing item in the sidebar
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_currentIndex < _sidebarFocusNodes.length) {
        _sidebarFocusNodes[_currentIndex].requestFocus();
        _scrollToCurrentIndex();
      }
    });
  }

  void _hideSidebarMenu() {
    setState(() {
      _showSidebar = false;
    });
    _mainPlayerFocus.requestFocus();
    _triggerOsd();
  }

  void _scrollToCurrentIndex() {
    if (_sidebarScrollController.hasClients) {
      final double targetOffset = (_currentIndex * 65.0) - 150.0;
      _sidebarScrollController.animateTo(
        targetOffset.clamp(0.0, _sidebarScrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  void _playNextChannel() {
    if (widget.playlist.isEmpty) return;
    _currentIndex = (_currentIndex + 1) % widget.playlist.length;
    _playChannel(widget.playlist[_currentIndex]);
  }

  void _playPreviousChannel() {
    if (widget.playlist.isEmpty) return;
    _currentIndex = (_currentIndex - 1 + widget.playlist.length) % widget.playlist.length;
    _playChannel(widget.playlist[_currentIndex]);
  }

  void _togglePlay() {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (_controller!.value.isPlaying) {
      _controller!.pause();
    } else {
      _controller!.play();
    }
    _triggerOsd();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final currentChannel = widget.playlist.isNotEmpty ? widget.playlist[_currentIndex] : null;
    final skyBlue = const Color(0xFF0EA5E9);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _mainPlayerFocus,
        autofocus: true,
        onKeyEvent: (node, event) {
          final isKeyDown = event is KeyDownEvent || event.runtimeType.toString().contains('RawKeyDownEvent');
          if (!isKeyDown) return KeyEventResult.ignored;

          // Key Handlers
          final key = event.logicalKey;
          
          if (_showSidebar) {
            // When sidebar is open, let standard focus handles categories
            if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.backspace) {
              _hideSidebarMenu();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          }

          if (key == LogicalKeyboardKey.arrowUp) {
            _playPreviousChannel();
            return KeyEventResult.handled;
          } else if (key == LogicalKeyboardKey.arrowDown) {
            _playNextChannel();
            return KeyEventResult.handled;
          } else if (key == LogicalKeyboardKey.arrowLeft) {
            _showSidebarMenu();
            return KeyEventResult.handled;
          } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.select || key == LogicalKeyboardKey.numpadEnter) {
            _togglePlay();
            return KeyEventResult.handled;
          } else if (key == LogicalKeyboardKey.arrowRight) {
            _triggerOsd();
            return KeyEventResult.handled;
          } else if (key == LogicalKeyboardKey.keyF || key == LogicalKeyboardKey.gameButtonY) {
            _toggleFavoriteCurrent();
            return KeyEventResult.handled;
          } else if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.backspace) {
            // Go back
            Navigator.of(context).pop();
            return KeyEventResult.handled;
          }

          return KeyEventResult.ignored;
        },
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) {
            if (!_mainPlayerFocus.hasFocus) {
              _mainPlayerFocus.requestFocus();
            }
          },
          child: Stack(
            children: [
            // 1. Video stream layout
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleOsdTouch,
              child: Center(
                child: _controller != null && _controller!.value.isInitialized
                    ? AspectRatio(
                        aspectRatio: _controller!.value.aspectRatio,
                        child: VideoPlayer(_controller!),
                      )
                    : const SizedBox.shrink(),
              ),
            ),

            // 2. Loading state cover
            if (_isLoading)
              Container(
                color: Colors.black.withOpacity(0.8),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(color: Color(0xFF0EA5E9)),
                      const SizedBox(height: 20),
                      Text(
                        currentChannel != null ? '正在载入: ${currentChannel.name}' : '加载中...',
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),

            // 3. Error layout
            if (_hasError)
              Container(
                color: Colors.black.withOpacity(0.9),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 60),
                        const SizedBox(height: 16),
                        Text(
                          '播放出错: ${currentChannel?.name}',
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '错误原因: $_errorMessage',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TvFocusable(
                              onTap: () => _playChannel(widget.playlist[_currentIndex]),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                color: skyBlue,
                                child: const Text('重试播放', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 16),
                            TvFocusable(
                              onTap: () => _playNextChannel(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                color: Colors.white.withOpacity(0.1),
                                child: const Text('换下一台', style: TextStyle(color: Colors.white)),
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                ),
              ),

            // 4b. Top OSD Back Button
            if (_showOsd && !_showSidebar)
              Positioned(
                top: 30,
                left: 30,
                child: AnimatedOpacity(
                  opacity: _showOsd ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: TvFocusable(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E293B).withOpacity(0.85),
                        shape: BoxShape.circle,
                        border: Border.all(color: skyBlue.withOpacity(0.3)),
                      ),
                      child: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
                    ),
                  ),
                ),
              ),

            // 4. Custom OSD Overlay (Channel Name info banner)
            if (_showOsd && currentChannel != null)
              Positioned(
                bottom: 30,
                left: 30,
                right: 30,
                child: AnimatedOpacity(
                  opacity: _showOsd ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withOpacity(0.85),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: skyBlue.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        // Status Icon
                        GestureDetector(
                          onTap: _togglePlay,
                          child: Icon(
                            _controller?.value.isPlaying == true ? Icons.pause : Icons.play_arrow,
                            color: skyBlue,
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 16),
                        // Channel details
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currentChannel.name,
                                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '分类: ${currentChannel.category}  •  分辨率: ${_controller?.value.size.width.toInt() ?? 0}x${_controller?.value.size.height.toInt() ?? 0}',
                                style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        // Index details
                        const SizedBox(width: 16),
                        // Channels button for touchscreen users
                        TvFocusable(
                          onTap: _showSidebarMenu,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.menu, color: skyBlue, size: 20),
                                const SizedBox(width: 6),
                                const Text(
                                  '频道',
                                  style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        GestureDetector(
                          onTap: _toggleFavoriteCurrent,
                          child: Icon(
                            widget.favoriteUrls.contains(currentChannel.url)
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: widget.favoriteUrls.contains(currentChannel.url)
                                ? Colors.redAccent
                                : Colors.white60,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Text(
                          '${_currentIndex + 1} / ${widget.playlist.length}',
                          style: TextStyle(color: skyBlue, fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // 5. Slide-out Left Sidebar Menu (Channel List)
            if (_showSidebar)
              Positioned(
                top: 0,
                left: 0,
                bottom: 0,
                width: 320,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A).withOpacity(0.9),
                    border: Border(right: BorderSide(color: skyBlue.withOpacity(0.2), width: 1.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Text(
                          currentChannel?.category ?? '频道列表',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          controller: _sidebarScrollController,
                          itemCount: widget.playlist.length,
                          itemExtent: 65,
                          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 20),
                          itemBuilder: (context, index) {
                            final channel = widget.playlist[index];
                            final isPlayingThis = index == _currentIndex;
                            
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4.0),
                              child: TvFocusable(
                                focusNode: _sidebarFocusNodes[index],
                                onTap: () {
                                  _currentIndex = index;
                                  _playChannel(widget.playlist[_currentIndex]);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  alignment: Alignment.centerLeft,
                                  decoration: BoxDecoration(
                                    color: isPlayingThis 
                                        ? skyBlue.withOpacity(0.15) 
                                        : Colors.white.withOpacity(0.03),
                                  ),
                                  child: Row(
                                    children: [
                                      if (isPlayingThis) ...[
                                        Icon(Icons.volume_up, color: skyBlue, size: 18),
                                        const SizedBox(width: 8),
                                      ],
                                      Expanded(
                                        child: Text(
                                          channel.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isPlayingThis ? skyBlue : Colors.white,
                                            fontWeight: isPlayingThis ? FontWeight.bold : FontWeight.normal,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      if (widget.favoriteUrls.contains(channel.url)) ...[
                                        const SizedBox(width: 8),
                                        const Icon(Icons.favorite, color: Colors.redAccent, size: 16),
                                      ],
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
          ],
        ),
      ),
    ),
  );
  }
}
