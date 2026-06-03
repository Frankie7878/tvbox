import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RemoteConfigServer {
  HttpServer? _server;
  final Function(String) onUrlReceived;

  RemoteConfigServer({required this.onUrlReceived});

  Future<void> start() async {
    final router = Router();

    // Serve HTML Web Portal
    router.get('/', (Request request) {
      return Response.ok(
        _getHtmlPage(),
        headers: {
          'content-type': 'text/html; charset=utf-8',
          'Access-Control-Allow-Origin': '*',
        },
      );
    });

    // API to get current URL
    router.get('/api/config', (Request request) async {
      final prefs = await SharedPreferences.getInstance();
      final currentUrl = prefs.getString('playlist_url') ?? '';
      return Response.ok(
        jsonEncode({'url': currentUrl}),
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'Access-Control-Allow-Origin': '*',
        },
      );
    });

    // API to update URL
    router.post('/api/config', (Request request) async {
      try {
        final payload = await request.readAsString();
        final data = jsonDecode(payload);
        final url = data['url'] as String;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('playlist_url', url);

        // Notify app interface to reload
        onUrlReceived(url);

        return Response.ok(
          jsonEncode({'status': 'success', 'message': '接口推送成功，电视已刷新！'}),
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
          },
        );
      } catch (e) {
        return Response.internalServerError(
          body: jsonEncode({'status': 'error', 'message': e.toString()}),
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
          },
        );
      }
    });

    // CORS preflight requests
    router.options('/api/config', (Request request) {
      return Response.ok('', headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type',
      });
    });

    // API to export favorites as m3u file
    router.get('/api/export_favorites', (Request request) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final favJsons = prefs.getStringList('favorite_channels_json') ?? [];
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
        return Response.ok(
          buffer.toString(),
          headers: {
            'content-type': 'text/plain; charset=utf-8',
            'content-disposition': 'attachment; filename="favorites.m3u"',
            'Access-Control-Allow-Origin': '*',
          },
        );
      } catch (e) {
        return Response.internalServerError(
          body: jsonEncode({'status': 'error', 'message': e.toString()}),
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
          },
        );
      }
    });

    router.options('/api/export_favorites', (Request request) {
      return Response.ok('', headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type',
      });
    });

    // API to get local playlist url (auto-sync url)
    router.get('/api/local_playlist_url', (Request request) async {
      final prefs = await SharedPreferences.getInstance();
      final localUrl = prefs.getString('local_playlist_url') ?? '';
      return Response.ok(
        jsonEncode({'url': localUrl}),
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'Access-Control-Allow-Origin': '*',
        },
      );
    });

    // API to update local playlist url
    router.post('/api/local_playlist_url', (Request request) async {
      try {
        final payload = await request.readAsString();
        final data = jsonDecode(payload);
        final url = data['url'] as String;

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('local_playlist_url', url);
        if (url.isEmpty) {
          await prefs.setString('local_playlist_content', '');
        }

        // Notify app to reload if current playlist is empty (default source)
        final currentUrl = prefs.getString('playlist_url') ?? '';
        if (currentUrl.isEmpty) {
          onUrlReceived('');
        }

        return Response.ok(
          jsonEncode({'status': 'success', 'message': '本地默认源自动同步 URL 设置成功！'}),
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
          },
        );
      } catch (e) {
        return Response.internalServerError(
          body: jsonEncode({'status': 'error', 'message': e.toString()}),
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
          },
        );
      }
    });

    // API to upload local playlist content directly
    router.post('/api/local_playlist', (Request request) async {
      try {
        final payload = await request.readAsString();
        String content = payload;
        
        // Support JSON format with {"content": "..."} or raw payload
        if (payload.trim().startsWith('{')) {
          try {
            final data = jsonDecode(payload);
            if (data is Map && data.containsKey('content')) {
              content = data['content'] as String;
            }
          } catch (_) {}
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('local_playlist_content', content);

        // Notify app to reload if current playlist is empty
        final currentUrl = prefs.getString('playlist_url') ?? '';
        if (currentUrl.isEmpty) {
          onUrlReceived('');
        }

        return Response.ok(
          jsonEncode({'status': 'success', 'message': '本地默认源内容更新成功！'}),
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
          },
        );
      } catch (e) {
        return Response.internalServerError(
          body: jsonEncode({'status': 'error', 'message': e.toString()}),
          headers: {
            'content-type': 'application/json; charset=utf-8',
            'Access-Control-Allow-Origin': '*',
          },
        );
      }
    });

    // CORS preflights
    router.options('/api/local_playlist_url', (Request request) {
      return Response.ok('', headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type',
      });
    });

    router.options('/api/local_playlist', (Request request) {
      return Response.ok('', headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type',
      });
    });


    try {
      // Start server on port 9978, listening to all network interfaces
      _server = await io.serve(router, InternetAddress.anyIPv4, 9978);
      print('Remote configuration server started on port ${_server?.port}');
    } catch (e) {
      print('Failed to start remote server: $e');
    }
  }

  void stop() {
    _server?.close(force: true);
    print('Remote configuration server stopped.');
  }

  String _getHtmlPage() {
    return '''
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>TVBox 电视直播助手</title>
    <style>
        :root {
            --primary: #0ea5e9;
            --primary-hover: #38bdf8;
            --bg-gradient: linear-gradient(135deg, #0b1329 0%, #1e293b 100%);
            --card-bg: rgba(30, 41, 59, 0.7);
            --card-border: rgba(14, 165, 233, 0.2);
            --text-color: #f8fafc;
            --text-muted: #94a3b8;
        }
        
        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
        }

        body {
            background: var(--bg-gradient);
            color: var(--text-color);
            min-height: 100vh;
            display: flex;
            justify-content: center;
            align-items: center;
            padding: 20px;
        }

        .container {
            width: 100%;
            max-width: 600px;
            background: var(--card-bg);
            backdrop-filter: blur(20px);
            -webkit-backdrop-filter: blur(20px);
            border: 1px solid var(--card-border);
            border-radius: 24px;
            padding: 40px;
            box-shadow: 0 20px 40px rgba(0, 0, 0, 0.4), 0 0 50px rgba(14, 165, 233, 0.1);
            animation: fadeIn 0.8s ease-out;
        }

        @keyframes fadeIn {
            from { opacity: 0; transform: translateY(20px); }
            to { opacity: 1; transform: translateY(0); }
        }

        .header {
            text-align: center;
            margin-bottom: 35px;
        }

        .header h1 {
            font-size: 2.2rem;
            font-weight: 800;
            background: linear-gradient(to right, #38bdf8, #0284c7);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            margin-bottom: 8px;
            letter-spacing: -0.5px;
        }

        .header p {
            color: var(--text-muted);
            font-size: 1rem;
        }

        .form-group {
            margin-bottom: 25px;
        }

        label {
            display: block;
            font-weight: 600;
            margin-bottom: 10px;
            color: #bae6fd;
            font-size: 0.95rem;
        }

        .input-wrapper {
            position: relative;
            display: flex;
        }

        input[type="text"] {
            width: 100%;
            padding: 16px 20px;
            border-radius: 14px;
            border: 2px solid rgba(14, 165, 233, 0.2);
            background: rgba(15, 23, 42, 0.6);
            color: var(--text-color);
            font-size: 1rem;
            transition: all 0.3s ease;
            box-shadow: inset 0 2px 4px rgba(0, 0, 0, 0.2);
        }

        input[type="text"]:focus {
            outline: none;
            border-color: var(--primary);
            box-shadow: 0 0 15px rgba(14, 165, 233, 0.3), inset 0 2px 4px rgba(0, 0, 0, 0.2);
            background: rgba(15, 23, 42, 0.8);
        }

        button {
            width: 100%;
            padding: 16px;
            border-radius: 14px;
            border: none;
            background: linear-gradient(135deg, #0ea5e9 0%, #0284c7 100%);
            color: white;
            font-size: 1.1rem;
            font-weight: 700;
            cursor: pointer;
            transition: all 0.3s ease;
            box-shadow: 0 4px 15px rgba(2, 132, 199, 0.4);
            margin-top: 10px;
        }

        button:hover {
            background: linear-gradient(135deg, #38bdf8 0%, #0ea5e9 100%);
            transform: translateY(-2px);
            box-shadow: 0 6px 20px rgba(2, 132, 199, 0.6);
        }

        button:active {
            transform: translateY(0);
        }

        .alert {
            padding: 15px 20px;
            border-radius: 12px;
            margin-top: 25px;
            display: none;
            font-weight: 500;
            animation: slideIn 0.3s ease-out;
        }

        @keyframes slideIn {
            from { opacity: 0; transform: translateY(-10px); }
            to { opacity: 1; transform: translateY(0); }
        }

        .alert-success {
            background: rgba(16, 185, 129, 0.15);
            border: 1px solid rgba(16, 185, 129, 0.3);
            color: #34d399;
        }

        .alert-error {
            background: rgba(239, 68, 68, 0.15);
            border: 1px solid rgba(239, 68, 68, 0.3);
            color: #f87171;
        }

        .quick-sources {
            margin-top: 35px;
            border-top: 1px solid rgba(255, 255, 255, 0.1);
            padding-top: 25px;
        }

        .quick-sources h3 {
            font-size: 1rem;
            color: var(--text-muted);
            margin-bottom: 15px;
            font-weight: 600;
        }

        .source-tags {
            display: flex;
            flex-wrap: wrap;
            gap: 12px;
        }

        .source-tag {
            background: rgba(255, 255, 255, 0.05);
            border: 1px solid rgba(255, 255, 255, 0.1);
            border-radius: 10px;
            padding: 10px 16px;
            font-size: 0.9rem;
            cursor: pointer;
            transition: all 0.2s ease;
            color: #e2e8f0;
        }

        .source-tag:hover {
            background: rgba(14, 165, 233, 0.1);
            border-color: rgba(14, 165, 233, 0.4);
            color: var(--primary-hover);
        }

        .footer {
            margin-top: 30px;
            text-align: center;
            font-size: 0.8rem;
            color: var(--text-muted);
        }
    </style>
</head>
<body>

<div class="container">
    <div class="header">
        <h1>TVBox 电视助手</h1>
        <p>推送播放接口/直播源地址到电视</p>
    </div>

    <div class="form-group">
        <label for="url-input">接口地址 (JSON, M3U 或 TXT 链接)</label>
        <div class="input-wrapper">
            <input type="text" id="url-input" placeholder="输入或粘贴 https://... 的接口地址" />
        </div>
        <button id="submit-btn">推送至电视</button>
    </div>

    <div class="form-group" style="margin-top: 30px; border-top: 1px solid rgba(255,255,255,0.1); padding-top: 25px;">
        <label style="color: #38bdf8; font-size: 1.1rem; margin-bottom: 15px;">🛠️ 本地默认源管理 (IPTV-API 自动同步)</label>
        
        <!-- Pull URL config -->
        <label for="local-url-input" style="font-size: 0.9rem; margin-top: 10px;">1. 自动同步 M3U/TXT 订阅地址 (如 Guovin/iptv-api 的 /m3u 地址)</label>
        <div class="input-wrapper" style="margin-bottom: 12px;">
            <input type="text" id="local-url-input" placeholder="输入 http://<IP>:8000/m3u 地址" />
        </div>
        <p style="font-size: 0.8rem; color: var(--text-muted); margin-top: -6px; margin-bottom: 12px;">提示：清空此地址并保存，可彻底清除本地缓存并恢复出厂内置的体育/央视源。</p>
        <button id="save-local-url-btn" style="background: linear-gradient(135deg, #0284c7 0%, #0369a1 100%); margin-bottom: 20px;">保存自动同步地址</button>

        <!-- File upload -->
        <label style="font-size: 0.9rem;">2. 手动上传直播源文件 (M3U 或 TXT 文件)</label>
        <div style="display: flex; gap: 10px; align-items: center; background: rgba(15, 23, 42, 0.6); padding: 10px 15px; border-radius: 14px; border: 2px solid rgba(14, 165, 233, 0.2); margin-bottom: 12px;">
            <input type="file" id="local-file-input" accept=".m3u,.m3u8,.txt" style="display: none;" />
            <button id="choose-file-btn" style="width: auto; margin-top: 0; padding: 10px 20px; font-size: 0.95rem; background: rgba(255,255,255,0.05); border: 1px solid rgba(255,255,255,0.1);">选择文件</button>
            <span id="file-name-span" style="color: var(--text-muted); font-size: 0.9rem;">未选择文件</span>
        </div>
        <button id="upload-file-btn" style="background: linear-gradient(135deg, #0d9488 0%, #0f766e 100%); display: none; margin-bottom: 20px;">开始上传文件</button>

        <!-- Push script instructions -->
        <label style="font-size: 0.9rem;">3. 脚本自动推送 (Guovin/iptv-api 定时更新后自动推送)</label>
        <div style="background: rgba(0,0,0,0.3); padding: 12px 16px; border-radius: 10px; border: 1px solid rgba(255,255,255,0.05); font-family: monospace; font-size: 0.85rem; color: #34d399; overflow-x: auto; word-break: break-all;">
            curl -X POST --data-binary @result.m3u http://<span class="tv-ip-placeholder"></span>/api/local_playlist
        </div>
    </div>

    <!-- Export Favorites Section -->
    <div class="form-group" style="margin-top: 30px; border-top: 1px solid rgba(255,255,255,0.1); padding-top: 25px;">
        <label style="color: #10b981; font-size: 1.1rem; margin-bottom: 15px;">📤 备份我的收藏 (Favorites Export)</label>
        <p style="font-size: 0.85rem; color: var(--text-muted); line-height: 1.5; margin-bottom: 15px;">
            将你在电视/平板上收藏的频道导出为标准的 M3U 格式文件。你可以下载后备份，或者发送给他人固化到 APP 中。
        </p>
        <a href="/api/export_favorites" style="text-decoration: none; display: block;" target="_blank">
            <button style="background: linear-gradient(135deg, #10b981 0%, #059669 100%); margin-top: 0; width: 100%;">📥 下载我的收藏 M3U 订阅源</button>
        </a>
    </div>

    <div id="alert-box" class="alert"></div>

    <div class="quick-sources">
        <h3>推荐中文接口 (多仓/聚合)</h3>
        <div class="source-tags">
            <div class="source-tag" data-url="http://www.饭太硬.com/tv">饭太硬 (主线)</div>
            <div class="source-tag" data-url="http://tvbox.王二小放牛娃.top">王二小 (多仓)</div>
            <div class="source-tag" data-url="http://tv.nxog.top/m/">欧歌 (多仓)</div>
            <div class="source-tag" data-url="">恢复默认源</div>
        </div>

        <h3 style="margin-top: 20px;">推荐国际源 (IPTV-org 全球免费公开卫星直播)</h3>
        <div class="source-tags">
            <div class="source-tag" data-url="https://iptv-org.github.io/iptv/index.m3u">IPTV 全球综合源</div>
            <div class="source-tag" data-url="https://iptv-org.github.io/iptv/categories/sports.m3u">IPTV 国际体育源</div>
            <div class="source-tag" data-url="https://iptv-org.github.io/iptv/categories/news.m3u">IPTV 国际新闻源</div>
        </div>
    </div>

    <div class="tutorial-panel" style="margin-top: 30px; padding: 20px; border-radius: 16px; background: rgba(255,255,255,0.03); border: 1px solid rgba(255,255,255,0.05); text-align: left;">
        <h3 style="font-size: 1rem; color: #bae6fd; margin-bottom: 12px; font-weight: 600;">💡 如何在电视上找到海外/外国节目？</h3>
        <p style="font-size: 0.85rem; color: var(--text-muted); line-height: 1.6; margin-bottom: 10px;">
            在上方一键推送多仓接口（如饭太硬、王二小等）或国际源到电视后，数据加载成功，你可以通过遥控器这样寻找节目：
        </p>
        <ul style="font-size: 0.85rem; color: var(--text-muted); line-height: 1.6; padding-left: 20px; margin-bottom: 0; list-style-type: disc;">
            <li style="margin-bottom: 6px;"><strong>进入电视直播：</strong>在电视主界面，选择进入<strong>「直播」</strong>板块。</li>
            <li style="margin-bottom: 6px;"><strong>翻找左侧分类列表：</strong>拿着遥控器往左侧的频道分类列表一直往下翻，优质的接口通常会维护以下分类：
                <ul style="padding-left: 15px; margin-top: 4px; list-style-type: circle;">
                    <li><strong>「港台海外」 / 「台湾香港」：</strong>中天新闻、TVB、纬来、三立等</li>
                    <li><strong>「欧美频道」 / 「美国电视」 / 「UK」：</strong>HBO、TNT、ESPN、BBC、CNN、Discovery、国家地理等</li>
                    <li><strong>「新马频道」 / 「Astro」：</strong>新加坡、马来西亚的华语及英文频道</li>
                    <li><strong>「日韩频道」：</strong>日本 NHK、富士、TBS，韩国 KBS、Mnet 等</li>
                </ul>
            </li>
            <li><strong>全球纯外语卫星源：</strong>一键推送上方的 <strong>IPTV 国际源</strong>，即可让 TVBox 化身为全球卫星电视接收机，收看数千个国家合法免费公开的直播流。</li>
        </ul>
    </div>

    <div class="footer">
        确保手机/电脑与电视连接在同一个局域网下
    </div>
</div>

<script>
    const urlInput = document.getElementById('url-input');
    const submitBtn = document.getElementById('submit-btn');
    const alertBox = document.getElementById('alert-box');

    const localUrlInput = document.getElementById('local-url-input');
    const saveLocalUrlBtn = document.getElementById('save-local-url-btn');
    const localFileInput = document.getElementById('local-file-input');
    const chooseFileBtn = document.getElementById('choose-file-btn');
    const fileNameSpan = document.getElementById('file-name-span');
    const uploadFileBtn = document.getElementById('upload-file-btn');

    // Populate placeholders
    document.querySelectorAll('.tv-ip-placeholder').forEach(el => {
        el.innerText = window.location.host;
    });

    // Load current config
    fetch('/api/config')
        .then(res => res.json())
        .then(data => {
            if (data.url) {
                urlInput.value = data.url;
            }
        })
        .catch(err => console.log('Get current config error:', err));

    // Load current local playlist sync URL
    fetch('/api/local_playlist_url')
        .then(res => res.json())
        .then(data => {
            if (data.url) {
                localUrlInput.value = data.url;
            }
        })
        .catch(err => console.log('Get local url error:', err));

    // Handle button push
    submitBtn.addEventListener('click', () => {
        const urlValue = urlInput.value.trim();
        pushConfig(urlValue);
    });

    // Handle Quick click
    document.querySelectorAll('.source-tag').forEach(tag => {
        tag.addEventListener('click', () => {
            const url = tag.getAttribute('data-url');
            urlInput.value = url;
            pushConfig(url);
        });
    });

    // Save auto-sync URL
    saveLocalUrlBtn.addEventListener('click', () => {
        const url = localUrlInput.value.trim();
        saveLocalUrlBtn.disabled = true;
        saveLocalUrlBtn.innerText = '正在保存...';

        fetch('/api/local_playlist_url', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ url: url })
        })
        .then(res => res.json())
        .then(data => {
            if (data.status === 'success') {
                showAlert(data.message, 'success');
            } else {
                showAlert(data.message || '保存失败', 'error');
            }
        })
        .catch(err => {
            console.error(err);
            showAlert('保存出错，请检查连接', 'error');
        })
        .finally(() => {
            saveLocalUrlBtn.disabled = false;
            saveLocalUrlBtn.innerText = '保存自动同步地址';
        });
    });

    // Choose file handler
    chooseFileBtn.addEventListener('click', () => {
        localFileInput.click();
    });

    localFileInput.addEventListener('change', () => {
        if (localFileInput.files.length > 0) {
            fileNameSpan.innerText = localFileInput.files[0].name;
            uploadFileBtn.style.display = 'block';
        } else {
            fileNameSpan.innerText = '未选择文件';
            uploadFileBtn.style.display = 'none';
        }
    });

    // Upload file content
    uploadFileBtn.addEventListener('click', () => {
        if (localFileInput.files.length === 0) return;
        
        const file = localFileInput.files[0];
        const reader = new FileReader();
        
        uploadFileBtn.disabled = true;
        uploadFileBtn.innerText = '正在上传...';

        reader.onload = function(e) {
            const fileContent = e.target.result;
            
            fetch('/api/local_playlist', {
                method: 'POST',
                headers: { 'Content-Type': 'text/plain; charset=utf-8' },
                body: fileContent
            })
            .then(res => res.json())
            .then(data => {
                if (data.status === 'success') {
                    showAlert(data.message, 'success');
                    localFileInput.value = '';
                    fileNameSpan.innerText = '未选择文件';
                    uploadFileBtn.style.display = 'none';
                } else {
                    showAlert(data.message || '上传失败', 'error');
                }
            })
            .catch(err => {
                console.error(err);
                showAlert('文件上传出错，请重试', 'error');
            })
            .finally(() => {
                uploadFileBtn.disabled = false;
                uploadFileBtn.innerText = '开始上传文件';
            });
        };

        reader.readAsText(file);
    });

    function pushConfig(url) {
        submitBtn.disabled = true;
        submitBtn.innerText = '正在推送...';
        
        fetch('/api/config', {
            method: 'POST',
            headers: {
                'Content-Type': 'application/json'
            },
            body: JSON.stringify({ url: url })
        })
        .then(res => res.json())
        .then(data => {
            if (data.status === 'success') {
                showAlert(data.message, 'success');
            } else {
                showAlert(data.message || '推送失败，请重试', 'error');
            }
        })
        .catch(err => {
            console.error(err);
            showAlert('连接电视服务出错，请检查网络并确认电视处于此界面。', 'error');
        })
        .finally(() => {
            submitBtn.disabled = false;
            submitBtn.innerText = '推送至电视';
        });
    }

    function showAlert(msg, type) {
        alertBox.innerText = msg;
        alertBox.className = 'alert alert-' + type;
        alertBox.style.display = 'block';
        
        setTimeout(() => {
            alertBox.style.display = 'none';
        }, 5000);
    }
</script>
</body>
</html>
''';
  }
}
