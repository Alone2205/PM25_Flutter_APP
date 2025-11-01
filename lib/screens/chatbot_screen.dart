// chatbot_screen.dart
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/strings.dart';

class ChatBotPage extends StatefulWidget {
  final String clientId;

  const ChatBotPage({Key? key, required this.clientId}) : super(key: key);

  @override
  _ChatBotPageState createState() => _ChatBotPageState();
}

class _ChatBotPageState extends State<ChatBotPage>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_ChatMessage> _messages = [];

  bool _isLocationLoading = true;
  bool _isSending = false;
  bool _didRestore = false;
  Position? _currentPosition;

  // ==== persist session with server ====
  String? _sessionId;
  String get _sessionKey => 'chat_session_${widget.clientId}';

  // ==== typing cloud position tuning ====
  static const double _typingCloudTop = -54;  // ลบมากขึ้น = ลอยสูงขึ้น
  static const double _typingCloudLeft = 10;  // ขยับระยะซ้าย/ขวา

  @override
  bool get wantKeepAlive => true;

  String get _historyKey => 'chat_history_${widget.clientId}';

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  @override
  void dispose() {
    _persistHistory();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await _restoreSessionId();   // โหลด sessionId ก่อน
    await _restoreHistory();

    final pos = await _getCurrentLocation();
    if (!mounted) return;

    setState(() {
      _currentPosition = pos;
      _isLocationLoading = false;

      if (!_didRestore) {
        _messages.add(
          _ChatMessage(
            text:
                "สวัสดีครับ ผม 'พี่หมอปรึก' AI แชทบอทที่พร้อมให้คำปรึกษาเบื้องต้นด้านสุขภาพครับ หากคุณมีอาการป่วยหรือต้องการความช่วยเหลือด้านสุขภาพ",
            isUser: false,
            ts: DateTime.now(),
          ),
        );
        if (_currentPosition == null) {
          _messages.add(
            _ChatMessage(
              text: "⚠️ ไม่สามารถดึงตำแหน่งปัจจุบันได้ ใช้พิกัดเริ่มต้นแทน",
              isUser: false,
              ts: DateTime.now(),
            ),
          );
        }
      }
    });

    _jumpToBottomNextFrame();
  }

  Future<void> _restoreSessionId() async {
    final prefs = await SharedPreferences.getInstance();
    _sessionId = prefs.getString(_sessionKey);
  }

  Future<void> _saveSessionId(String sid) async {
    _sessionId = sid;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, sid);
  }

  Future<void> _restoreHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyKey);
    if (raw == null || raw.isEmpty) {
      _didRestore = false;
      return;
    }
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) => _ChatMessage.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _messages
          ..clear()
          ..addAll(list);
        _didRestore = _messages.isNotEmpty;
      });
    } catch (_) {
      _didRestore = false;
    }
  }

  Future<void> _persistHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(
        _messages.map((m) => m.toJson()).toList(),
      );
      await prefs.setString(_historyKey, encoded);
    } catch (_) {}
  }

  Future<Position?> _getCurrentLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return null;
        }
      }
      return Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (_) {
      return null;
    }
  }

  void _jumpToBottomNextFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 60,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  // ---- helper: strip [STEP:...] tags (กันเหนียวฝั่ง client) ----
  String _cleanBot(String s) {
    final noTags = s.replaceAll(RegExp(r'\s*\[STEP:[A-Z]+\]\s*'), ' ');
    return noTags.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  Future<void> _sendMessage() async {
    if (_isSending || _isLocationLoading) return;

    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true, ts: DateTime.now()));
      _controller.clear();
      _isSending = true;
    });
    _persistHistory();
    _jumpToBottomNextFrame();

    final lat = _currentPosition?.latitude ?? 13.7563;
    final lng = _currentPosition?.longitude ?? 100.5018;

    final payload = <String, dynamic>{
      'message': text,
      'lat': lat,
      'lng': lng,
      'clientId': int.tryParse(widget.clientId) ?? 0,
      // ==== ส่ง sessionId ทุกครั้ง ====
      'sessionId': _sessionId ?? '',
    };

    try {
      final response = await http
          .post(
            Uri.parse(AppStrings.apiChat),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      Map<String, dynamic>? data;
      try {
        data = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        data = null;
      }

      if (!mounted) return;

      if (response.statusCode == 200 && data != null) {
        // ==== รับ sessionId จากเซิร์ฟเวอร์และเก็บ ====
        final sid = (data['sessionId'] as String?) ?? '';
        if (sid.isNotEmpty && sid != _sessionId) {
          await _saveSessionId(sid);
        }

        // reply (กันเหนียวลบแท็กอีกชั้น)
        final replyRaw = (data['reply'] as String?) ?? "ไม่มีข้อความตอบกลับ";
        final reply = _cleanBot(replyRaw);

        final recommendations = data['recommendations'] as List<dynamic>?;

        setState(() {
          _messages.add(
            _ChatMessage(text: reply, isUser: false, ts: DateTime.now()),
          );
          if (recommendations != null) {
            for (final rec in recommendations) {
              _messages.add(_ChatMessage(
                text: "🏥 ${_cleanBot(rec.toString())}",
                isUser: false,
                ts: DateTime.now(),
              ));
            }
          }
        });
      } else {
        final err =
            (data?['error'] as String?) ?? "เกิดข้อผิดพลาดไม่ทราบสาเหตุ";
        setState(() {
          _messages.add(_ChatMessage(
            text: "เกิดข้อผิดพลาด (${response.statusCode}): $err",
            isUser: false,
            ts: DateTime.now(),
          ));
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(_ChatMessage(
          text: "เกิดข้อผิดพลาดในการเชื่อมต่อ: $e",
          isUser: false,
          ts: DateTime.now(),
        ));
      });
    } finally {
      if (!mounted) return;
      setState(() => _isSending = false);
      _persistHistory();
      _jumpToBottomNextFrame();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      backgroundColor: Colors.grey[200],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.grey[800]),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'พี่หมอปรึก',
          style: TextStyle(
            color: Colors.grey[800],
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLocationLoading && !_didRestore
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    key: const PageStorageKey('chat_list'),
                    controller: _scrollController,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isUser = msg.isUser;

                      return Align(
                        alignment:
                            isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(12),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.8,
                          ),
                          decoration: BoxDecoration(
                            color: isUser ? Colors.blueAccent : Colors.grey[300],
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(isUser ? 16 : 4),
                              topRight: Radius.circular(isUser ? 4 : 16),
                              bottomLeft: const Radius.circular(16),
                              bottomRight: const Radius.circular(16),
                            ),
                          ),
                          child: SelectableText(
                            msg.text,
                            style: TextStyle(
                              color: isUser ? Colors.white : Colors.black87,
                              fontSize: 16,
                              height: 1.3,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // input row + typing cloud
          SafeArea(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              color: Colors.white,
              child: Stack(
                clipBehavior: Clip.none, // ต้องเปิดไว้ให้ลอยออกนอก Stack
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.only(left: 8),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: Colors.grey),
                          ),
                          child: TextField(
                            controller: _controller,
                            enabled: !_isSending && !_isLocationLoading,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _sendMessage(),
                            decoration: InputDecoration(
                              hintText: 'พิมพ์ข้อความ..',
                              hintStyle: TextStyle(color: Colors.grey[600]),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: Icon(
                          Icons.send,
                          color:
                              _isSending ? Colors.grey[400] : Colors.grey[800],
                        ),
                        onPressed: _isSending ? null : _sendMessage,
                      ),
                    ],
                  ),

                  if (_isSending)
                    Positioned(
                      left: _typingCloudLeft,
                      top: _typingCloudTop, // ยกขึ้นกว่าของเดิม (-54)
                      child: IgnorePointer( // กันบังการแตะช่องพิมพ์
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(4),
                              topRight: Radius.circular(16),
                              bottomLeft: Radius.circular(16),
                              bottomRight: Radius.circular(16),
                            ),
                            boxShadow: [
                              BoxShadow(
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                                color: Colors.black.withOpacity(0.08),
                              ),
                            ],
                          ),
                          child: const TypingCloudIndicator(
                            size: 28,
                            dotSize: 5,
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
    );
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;
  final DateTime ts;

  _ChatMessage({
    required this.text,
    required this.isUser,
    required this.ts,
  });

  Map<String, dynamic> toJson() => {
        'text': text,
        'isUser': isUser,
        'ts': ts.toIso8601String(),
      };

  factory _ChatMessage.fromJson(Map<String, dynamic> json) => _ChatMessage(
        text: json['text'] as String? ?? '',
        isUser: json['isUser'] as bool? ?? false,
        ts: DateTime.tryParse(json['ts'] as String? ?? '') ?? DateTime.now(),
      );
}

/// ไอคอน "ก้อนเมฆ + จุด ๆ ขยับ"
class TypingCloudIndicator extends StatefulWidget {
  final double size;       // ขนาดก้อนเมฆ
  final double dotSize;    // ขนาดจุด
  final Duration speed;    // ความเร็วแอนิเมชัน

  const TypingCloudIndicator({
    Key? key,
    this.size = 36,
    this.dotSize = 6,
    this.speed = const Duration(milliseconds: 900),
  }) : super(key: key);

  @override
  State<TypingCloudIndicator> createState() => _TypingCloudIndicatorState();
}

class _TypingCloudIndicatorState extends State<TypingCloudIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.speed)..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cloudColor = Colors.grey[500];
    final dotColor = Colors.white;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.cloud, size: widget.size, color: cloudColor),
          AnimatedBuilder(
            animation: _c,
            builder: (_, __) {
              Widget dot(int i) {
                final phase = (_c.value + i * 0.2) % 1.0;
                final t = math.sin(phase * 2 * math.pi);
                final opacity = 0.35 + 0.65 * t.abs();
                final lift = 1.5 * t;

                return Transform.translate(
                  offset: Offset(0, -lift),
                  child: Opacity(
                    opacity: opacity,
                    child: Container(
                      width: widget.dotSize,
                      height: widget.dotSize,
                      margin: EdgeInsets.symmetric(
                        horizontal: widget.dotSize * 0.35,
                      ),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }

              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [dot(0), dot(1), dot(2)],
              );
            },
          ),
        ],
      ),
    );
  }
}
