import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sosial_media/firebase/call_service.dart';
import 'package:sosial_media/screens/call_room_video_screen.dart';
import 'package:sosial_media/widgets/user_avatar_image.dart';

class IncomingCallVideoScreen extends StatefulWidget {
  final String callerName;
  final String callerAvatar;
  final String? roomUrl;
  final bool isOutgoing;

  const IncomingCallVideoScreen({
    super.key,
    this.callerName = 'Teman',
    this.callerAvatar = '',
    this.roomUrl,
    this.isOutgoing = false,
  });

  @override
  State<IncomingCallVideoScreen> createState() =>
      _IncomingCallVideoScreenState();
}

class _IncomingCallVideoScreenState extends State<IncomingCallVideoScreen> {
  static const MethodChannel _mediaChannel =
      MethodChannel('qcumber/media_permissions');

  bool _hasCameraPermission = false;
  bool _isCameraOff = false;
  late String _callStatusText;
  Timer? _ringingTimer;

  @override
  void initState() {
    super.initState();
    _callStatusText = widget.isOutgoing ? 'Memanggil...' : 'Berdering...';
    if (widget.isOutgoing) {
      _ringingTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _callStatusText = 'Berdering...');
        }
      });
    }
    _initCameraPermission();
  }

  @override
  void dispose() {
    _ringingTimer?.cancel();
    super.dispose();
  }

  Future<void> _initCameraPermission() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final granted =
          await _mediaChannel.invokeMethod<bool>('requestCameraPermission');
      if (mounted) {
        setState(() => _hasCameraPermission = granted == true);
      }
    } catch (_) {}
  }

  void _declineCall(BuildContext context) {
    Navigator.of(context).pop();
  }

  Future<void> _acceptCall(BuildContext context) async {
    if (widget.roomUrl != null && widget.roomUrl!.isNotEmpty) {
      final launched =
          await CallService.instance.openMeeting(widget.roomUrl!);
      if (!context.mounted) return;
      if (launched) {
        Navigator.of(context).pop();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat membuka ruang video call.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            CallRoomVideoScreen(
          callerName: widget.callerName,
          callerAvatar: widget.callerAvatar,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  Widget _buildCameraBackground() {
    if (_isCameraOff) {
      return Container(color: const Color(0xFF0F172A));
    }
    if (!kIsWeb && Platform.isAndroid && _hasCameraPermission) {
      return const AndroidView(
        viewType: 'qcumber/live_camera_view',
        layoutDirection: TextDirection.ltr,
      );
    }
    return Container(color: const Color(0xFF0F172A));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Kamera langsung dari perangkat (atau gelap saat kamera dimatikan)
          _buildCameraBackground(),

          // 2. Gradient halus agar foto profil dan tombol terlihat jelas
          IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.55),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),

          // 3. Foto profil di tengah & tombol kontrol di bawah
          SafeArea(
            child: Stack(
              children: [
                // Foto Profil Pengguna & Status Panggilan (Memanggil... / Berdering...)
                Align(
                  alignment: const Alignment(0, -0.15),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 220,
                        height: 220,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0.28),
                              Colors.white.withValues(alpha: 0.1),
                              Colors.transparent,
                            ],
                            stops: const [0.45, 0.75, 1.0],
                          ),
                        ),
                        child: Container(
                          width: 164,
                          height: 164,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: UserAvatarImage(
                            imageUrl: widget.callerAvatar,
                            size: 164,
                            backgroundColor: const Color(0xFF1B4D3E),
                            iconColor: Colors.white,
                            iconSize: 76,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          widget.callerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'sans-serif',
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.3,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _callStatusText,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Tombol Bawah: Matikan Kamera & Matikan Telepon (plus Terima jika panggilan masuk)
                Positioned(
                  left: 48,
                  right: 48,
                  bottom: 48,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Tombol Matikan / Nyalakan Kamera
                      GestureDetector(
                        onTap: () {
                          setState(() => _isCameraOff = !_isCameraOff);
                        },
                        child: Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _isCameraOff
                                ? Colors.white.withValues(alpha: 0.28)
                                : const Color(0xFF1E293B).withValues(alpha: 0.85),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            _isCameraOff
                                ? Icons.videocam_off_rounded
                                : Icons.videocam_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),

                      // Tombol Matikan Telepon
                      GestureDetector(
                        onTap: () => _declineCall(context),
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFDE1F1F),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFDE1F1F)
                                    .withValues(alpha: 0.5),
                                blurRadius: 14,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.call_end,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),

                      if (!widget.isOutgoing)
                        GestureDetector(
                          onTap: () => _acceptCall(context),
                          child: Container(
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF22C55E),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF22C55E)
                                      .withValues(alpha: 0.5),
                                  blurRadius: 14,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.call,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                        ),
                    ],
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
