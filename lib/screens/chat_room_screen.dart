import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sosial_media/firebase/notification_service.dart';
import 'package:sosial_media/firebase/call_service.dart';
import 'package:sosial_media/firebase/post_service.dart';
import 'package:sosial_media/firebase/social_service.dart';
import 'package:sosial_media/mode_gelap_terang/theme_controller.dart';
import 'package:sosial_media/profil/user_profil_page.dart';
import 'package:sosial_media/screens/incoming_call_audio_screen.dart';
import 'package:sosial_media/screens/incoming_call_video_screen.dart';
import 'package:sosial_media/services/api_service.dart';
import 'package:sosial_media/widgets/full_photo_viewer_page.dart';
import 'package:sosial_media/widgets/location_picker_page.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';
import 'package:sosial_media/screens/kirim_gambar.dart';
import 'package:sosial_media/widgets/popups/dokumen_gambar_sheet.dart';
import 'package:sosial_media/widgets/user_avatar_image.dart';

/// Model pesan dalam ruang percakapan
class ChatMessage {
  final String? id;
  final String text;
  final bool isMe;
  final String time;
  final String type;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final String? imageAsset;
  final String? fileName;
  final String? filePath;
  final String? fileData;
  final int? fileSize;
  final String? audioData;
  final int? audioDuration;
  final String? roomUrl;
  final bool isVideoCall;

  const ChatMessage({
    this.id,
    required this.text,
    required this.isMe,
    required this.time,
    this.type = 'text',
    this.latitude,
    this.longitude,
    this.locationName,
    this.imageAsset,
    this.fileName,
    this.filePath,
    this.fileData,
    this.fileSize,
    this.audioData,
    this.audioDuration,
    this.roomUrl,
    this.isVideoCall = false,
  });

  bool get isAudio =>
      type == 'audio' || (audioData != null && audioData!.isNotEmpty);

  bool get isCall =>
      type == 'call' ||
      text.startsWith('📞 Panggilan') ||
      text.startsWith('📹 Panggilan') ||
      text.contains('https://meet.jit.si/qcumber-');

  bool get resolvedIsVideoCall =>
      isVideoCall || text.contains('Panggilan video');

  String? get resolvedCallRoomUrl {
    if (roomUrl != null && roomUrl!.trim().isNotEmpty) {
      return roomUrl!.trim();
    }
    return RegExp(r'https://meet\.jit\.si/\S+').firstMatch(text)?.group(0);
  }

  bool get isLocation {
    final lat = latitude;
    final lng = longitude;
    if (lat == null || lng == null) return false;
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
  }
}

class ChatRoomScreen extends StatefulWidget {
  final String contactName;
  final String avatarAsset;
  final String? peerUid;
  final String peerUsername;

  const ChatRoomScreen({
    super.key,
    this.contactName = 'Teman',
    this.avatarAsset = '',
    this.peerUid,
    this.peerUsername = '',
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  static const MethodChannel _mediaChannel =
      MethodChannel('qcumber/media_permissions');

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // Daftar pesan percakapan
  late List<ChatMessage> _messages;
  StreamSubscription<List<QueryDocumentSnapshot<Map<String, dynamic>>>>?
      _messagesSub;
  StreamSubscription<AppUserProfile?>? _peerProfileSub;
  AppUserProfile? _peerProfile;
  Timer? _peerStatusTimer;

  bool _isRecordingVoice = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  String? _playingVoiceId;

  bool get _isRealtimeChat {
    final myUid = SocialService.instance.currentUid;
    final peer = widget.peerUid;
    return myUid != null &&
        myUid.isNotEmpty &&
        peer != null &&
        peer.isNotEmpty &&
        peer != myUid;
  }

  @override
  void initState() {
    super.initState();
    _mediaChannel.setMethodCallHandler((call) async {
      if (call.method == 'onVoicePlaybackCompleted') {
        final completedId = call.arguments?.toString();
        if (mounted &&
            (_playingVoiceId == null || _playingVoiceId == completedId)) {
          setState(() => _playingVoiceId = null);
        }
      }
    });
    if (_isRealtimeChat) {
      _messages = [];
      _subscribeMessages();
      _subscribePeerPresence();
    } else {
      _messages = [];
    }
  }

  void _subscribePeerPresence() {
    final peerUid = widget.peerUid;
    if (peerUid == null || peerUid.isEmpty) return;
    try {
      _peerProfileSub = SocialService.instance
          .streamUserProfile(peerUid)
          .listen((profile) {
        if (mounted) {
          setState(() => _peerProfile = profile);
        }
      }, onError: (_) {});
      _peerStatusTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) {
          if (mounted) setState(() {});
        },
      );
    } catch (_) {}
  }

  void _subscribeMessages() {
    final myUid = SocialService.instance.currentUid;
    final peerUid = widget.peerUid;
    if (myUid == null || peerUid == null) return;
    NotificationService.instance.activeChatPeerUid = peerUid;
    final chatId = SocialService.buildChatId(myUid, peerUid);

    try {
      _messagesSub =
          SocialService.instance.streamMessages(chatId).listen((docs) {
        if (!mounted) return;
        final mapped = docs.map((doc) {
          final d = doc.data();
          final senderUid = (d['senderUid'] ?? '').toString();
          final rawTs = d['createdAt'];
          String timeStr = '';
          if (rawTs is Timestamp) {
            final dt = rawTs.toDate();
            timeStr =
                '${dt.hour.toString().padLeft(2, '0')}.${dt.minute.toString().padLeft(2, '0')}';
          }
          return ChatMessage(
            id: doc.id,
            text: (d['text'] ?? '').toString(),
            isMe: senderUid == myUid,
            time: timeStr,
            type: (d['type'] ?? 'text').toString(),
            imageAsset: d['imageAsset']?.toString(),
            fileName: d['fileName']?.toString(),
            filePath: d['filePath']?.toString(),
            fileData: d['fileData']?.toString(),
            fileSize: (d['fileSize'] as num?)?.toInt(),
            audioData: d['audioData']?.toString(),
            audioDuration: (d['audioDuration'] as num?)?.toInt(),
            latitude: (d['latitude'] as num?)?.toDouble(),
            longitude: (d['longitude'] as num?)?.toDouble(),
            locationName: d['locationName']?.toString(),
            roomUrl: d['roomUrl']?.toString(),
            isVideoCall: d['isVideo'] == true,
          );
        }).toList();

        setState(() {
          _messages = mapped;
        });
        _scrollToBottom();
      }, onError: (Object e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal memuat pesan: $e',
                style: const TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      });
    } catch (e) {
      debugPrint('[ChatRoomScreen] Gagal subscribe pesan: $e');
    }
  }

  @override
  void dispose() {
    if (NotificationService.instance.activeChatPeerUid == widget.peerUid) {
      NotificationService.instance.activeChatPeerUid = null;
    }
    _recordingTimer?.cancel();
    if (_isRecordingVoice) {
      unawaited(_mediaChannel.invokeMethod('cancelVoiceRecording').catchError((_) {}));
    }
    if (_playingVoiceId != null) {
      unawaited(_mediaChannel.invokeMethod('stopVoiceNote').catchError((_) {}));
    }
    _mediaChannel.setMethodCallHandler(null);
    _peerStatusTimer?.cancel();
    _peerProfileSub?.cancel();
    _messagesSub?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Menampilkan Pop Up "Dokumen/gambar"
  Future<void> _showDokumenGambarPopup() async {
    final option = await DokumenGambarSheet.show(context);
    if (!mounted || option == null) return;

    if (option == 'pdf') {
      await _pickAndSendPdf();
    } else if (option == 'foto') {
      await _openGalleryImagePicker();
    }
  }

  Future<void> _openGalleryImagePicker() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (context) => KirimGambarScreen(
          contactName: widget.contactName,
          avatarAsset: widget.avatarAsset,
        ),
      ),
    );

    if (result != null && mounted) {
      final String? image = result['image'] as String?;
      final String caption = (result['caption'] as String?) ?? '';
      if (image != null && image.isNotEmpty) {
        await _sendImage(image, caption: caption);
      }
    }
  }

  Future<bool> _ensureFileAccessPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final hasPerm =
          await _mediaChannel.invokeMethod<bool>('hasFilePermission');
      if (hasPerm == true) return true;

      final requested =
          await _mediaChannel.invokeMethod<bool>('requestFilePermission');
      if (requested == true) return true;

      if (!mounted) return false;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'Izin Akses Dokumen',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          content: Text(
            'Izinkan Qcumber mengakses file dan dokumen PDF yang tersimpan di perangkat Anda?',
            style: GoogleFonts.poppins(fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(color: Colors.grey[700]),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'Izinkan',
                style: GoogleFonts.poppins(
                  color: QcumberColors.primaryGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
      if (confirmed == true) {
        await _mediaChannel.invokeMethod<bool>('confirmFilePermission');
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _pickAndSendPdf() async {
    final allowed = await _ensureFileAccessPermission();
    if (!allowed || !mounted) return;

    try {
      final picked =
          await _mediaChannel.invokeMapMethod<String, dynamic>('pickPdfFile');
      if (picked == null || !mounted) return;

      final fileName = (picked['fileName'] ?? '').toString().trim();
      final filePath = (picked['filePath'] ?? '').toString().trim();
      final fileData = (picked['fileData'] ?? '').toString().trim();
      final fileSize = (picked['fileSize'] as num?)?.toInt();

      if (fileName.isEmpty) return;
      if (_isRealtimeChat && fileData.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Ukuran file PDF melebihi batas 650 KB. Pilih file PDF yang lebih ringan agar dapat dibuka oleh penerima.',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      await _sendFileMessage(
        fileName,
        filePath: filePath,
        fileData: fileData,
        fileSize: fileSize,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memilih file PDF: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _openPdfMessage(ChatMessage msg) async {
    try {
      final opened = await _mediaChannel.invokeMethod<bool>('openDocument', {
        'filePath': msg.filePath,
        'fileData': msg.fileData,
        'fileName': msg.fileName ?? 'dokumen.pdf',
      });
      if (opened != true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Dokumen tidak dapat dibuka. Pastikan ada aplikasi pembaca PDF di perangkat.',
            ),
            backgroundColor: QcumberColors.primaryGreen,
          ),
        );
      }
    } catch (_) {}
  }

  String _formatDuration(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _startVoiceRecording() async {
    if (_isRecordingVoice) return;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final granted =
            await _mediaChannel.invokeMethod<bool>('requestAudioPermission');
        if (granted != true) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Izin mikrofon diperlukan untuk merekam pesan suara.',
                  style: TextStyle(color: Colors.white),
                ),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
          return;
        }
        final started =
            await _mediaChannel.invokeMethod<bool>('startVoiceRecording');
        if (started != true) return;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal memulai rekaman suara: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
        return;
      }
    }

    _recordingTimer?.cancel();
    setState(() {
      _isRecordingVoice = true;
      _recordingSeconds = 0;
    });
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isRecordingVoice) return;
      setState(() => _recordingSeconds += 1);
    });
  }

  Future<void> _cancelVoiceRecording() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _recordingSeconds = 0;
      });
    }
    try {
      await _mediaChannel.invokeMethod('cancelVoiceRecording');
    } catch (_) {}
  }

  Future<void> _stopAndSendVoiceNote() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    final recordedSec = _recordingSeconds;
    if (mounted) {
      setState(() {
        _isRecordingVoice = false;
        _recordingSeconds = 0;
      });
    }

    try {
      final res = await _mediaChannel
          .invokeMapMethod<String, dynamic>('stopVoiceRecording');
      if (res == null || !mounted) return;

      final durationMs = (res['durationMs'] as num?)?.toInt() ?? 0;
      final durationSec = math.max(1, durationMs > 0 ? (durationMs / 1000).round() : recordedSec);
      final audioData = (res['audioData'] ?? '').toString().trim();
      final localPath = (res['path'] ?? '').toString().trim();
      final payload = audioData.isNotEmpty ? audioData : localPath;
      if (payload.isEmpty) return;

      if (_isRealtimeChat && audioData.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Durasi pesan suara terlalu panjang untuk dikirim.'),
            backgroundColor: Colors.redAccent,
          ),
        );
        return;
      }

      await _sendVoiceMessage(payload, durationSec);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim pesan suara: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _sendVoiceMessage(String audioData, int durationSec) async {
    final label = 'Pesan suara (${_formatDuration(durationSec)})';
    if (_isRealtimeChat) {
      try {
        await SocialService.instance.sendMessage(
          peerUid: widget.peerUid!,
          peerName: widget.contactName,
          peerUsername: widget.peerUsername,
          peerPhotoUrl: widget.avatarAsset,
          text: label,
          type: 'audio',
          audioData: audioData,
          audioDuration: durationSec,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim pesan suara: $e')),
          );
        }
      }
      return;
    }

    setState(() {
      _messages.add(
        ChatMessage(
          id: 'local_voice_${DateTime.now().millisecondsSinceEpoch}',
          text: label,
          isMe: true,
          time: TimeOfDay.now().format(context),
          type: 'audio',
          audioData: audioData,
          audioDuration: durationSec,
        ),
      );
    });
    _scrollToBottom();
  }

  Future<void> _togglePlayVoiceNote(ChatMessage msg, String msgId) async {
    if (_playingVoiceId == msgId) {
      setState(() => _playingVoiceId = null);
      try {
        await _mediaChannel.invokeMethod('stopVoiceNote');
      } catch (_) {}
      return;
    }

    final data = msg.audioData ?? '';
    if (data.isEmpty) return;

    setState(() => _playingVoiceId = msgId);
    try {
      final ok = await _mediaChannel.invokeMethod<bool>('playVoiceNote', {
        'data': data,
        'messageId': msgId,
      });
      if (ok != true && mounted) {
        setState(() => _playingVoiceId = null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat memutar pesan suara'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _playingVoiceId = null);
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear();

    if (_isRealtimeChat) {
      try {
        await SocialService.instance.sendMessage(
          peerUid: widget.peerUid!,
          peerName: widget.contactName,
          peerUsername: widget.peerUsername,
          peerPhotoUrl: widget.avatarAsset,
          text: text,
          type: 'text',
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Gagal mengirim pesan: $e',
                style: const TextStyle(color: Colors.white),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } else {
      setState(() {
        _messages.add(
          ChatMessage(
            text: text,
            isMe: true,
            time: TimeOfDay.now().format(context),
          ),
        );
      });
    }

    _scrollToBottom();
  }

  /// Mengirim foto langsung ke dalam percakapan (muncul gelembung gambar)
  Future<void> _sendImage(String path, {String caption = ''}) async {
    String resolvedImage = path;
    if (!path.startsWith('assets/') &&
        !path.startsWith('http://') &&
        !path.startsWith('https://') &&
        !path.startsWith('data:image/')) {
      try {
        if (!kIsWeb && Platform.isAndroid) {
          final compressed = await _mediaChannel.invokeMethod<String>(
            'compressImageForChat',
            {'path': path},
          );
          if (compressed != null && compressed.isNotEmpty) {
            resolvedImage = compressed;
          }
        }
        if (resolvedImage == path && _isRealtimeChat) {
          resolvedImage = await PostService.prepareShareableImage(path);
        }
      } catch (e) {
        if (mounted && _isRealtimeChat) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal memproses gambar: $e'),
              backgroundColor: Colors.redAccent,
            ),
          );
          return;
        }
      }
    }

    if (_isRealtimeChat) {
      try {
        await SocialService.instance.sendMessage(
          peerUid: widget.peerUid!,
          peerName: widget.contactName,
          peerUsername: widget.peerUsername,
          peerPhotoUrl: widget.avatarAsset,
          text: caption,
          type: 'image',
          imageAsset: resolvedImage,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim gambar: $e')),
          );
        }
      }
      return;
    }

    setState(() {
      _messages.add(
        ChatMessage(
          text: caption,
          imageAsset: resolvedImage,
          isMe: true,
          time: TimeOfDay.now().format(context),
        ),
      );
    });

    _scrollToBottom();
  }

  /// Mengirim file dokumen langsung ke dalam percakapan
  Future<void> _sendFileMessage(
    String fileName, {
    String? filePath,
    String? fileData,
    int? fileSize,
  }) async {
    if (_isRealtimeChat) {
      try {
        await SocialService.instance.sendMessage(
          peerUid: widget.peerUid!,
          peerName: widget.contactName,
          peerUsername: widget.peerUsername,
          peerPhotoUrl: widget.avatarAsset,
          text: 'Mengirim file: $fileName',
          type: 'file',
          fileName: fileName,
          filePath: filePath,
          fileData: fileData,
          fileSize: fileSize,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim dokumen: $e')),
          );
        }
      }
      return;
    }

    setState(() {
      _messages.add(
        ChatMessage(
          text: 'Mengirim file: $fileName',
          isMe: true,
          time: TimeOfDay.now().format(context),
          type: 'file',
          fileName: fileName,
          filePath: filePath,
          fileData: fileData,
          fileSize: fileSize,
        ),
      );
    });

    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendLocationMessage() async {
    final result = await LocationPickerPage.pick(context);
    if (result == null || !mounted) return;

    final locationName =
        (result['location_name'] as String?)?.trim().isNotEmpty == true
            ? (result['location_name'] as String).trim()
            : 'Lokasi Terpilih';
    final latitude = (result['latitude'] as num?)?.toDouble();
    final longitude = (result['longitude'] as num?)?.toDouble();
    if (latitude == null || longitude == null) return;

    if (_isRealtimeChat) {
      try {
        await SocialService.instance.sendMessage(
          peerUid: widget.peerUid!,
          peerName: widget.contactName,
          peerUsername: widget.peerUsername,
          peerPhotoUrl: widget.avatarAsset,
          text: locationName,
          type: 'location',
          latitude: latitude,
          longitude: longitude,
          locationName: locationName,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim lokasi: $e')),
          );
        }
      }
      return;
    }

    setState(() {
      _messages.add(
        ChatMessage(
          text: locationName,
          isMe: true,
          time: TimeOfDay.now().format(context),
          latitude: latitude,
          longitude: longitude,
          locationName: locationName,
        ),
      );
    });

    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showAttachmentMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE9F1E4),
                  child: Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFF165540),
                  ),
                ),
                title: const Text(
                  'Kirim Lokasi',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF165540),
                  ),
                ),
                subtitle: const Text(
                  'Pilih titik di peta atau gunakan GPS saat ini',
                  style: TextStyle(fontSize: 12, color: Color(0xFF536947)),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendLocationMessage();
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE9F1E4),
                  child: Icon(
                    Icons.image_outlined,
                    color: Color(0xFF165540),
                  ),
                ),
                title: const Text(
                  'Dokumen / Foto',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF165540),
                  ),
                ),
                subtitle: const Text(
                  'Kirim file PDF atau pilih foto untuk dikirim',
                  style: TextStyle(fontSize: 12, color: Color(0xFF536947)),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showDokumenGambarPopup();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAudioCall() async {
    String? roomUrl;
    if (_isRealtimeChat) {
      try {
        roomUrl = await CallService.instance.startCall(
          peerUid: widget.peerUid!,
          peerName: widget.contactName,
          peerUsername: widget.peerUsername,
          peerPhotoUrl: widget.avatarAsset,
          isVideo: false,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal memulai panggilan suara: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }
    final resolvedName =
        (_peerProfile != null && _peerProfile!.name.trim().isNotEmpty)
            ? _peerProfile!.name
            : widget.contactName;
    final resolvedAvatar =
        (_peerProfile != null && _peerProfile!.photoUrl.trim().isNotEmpty)
            ? _peerProfile!.photoUrl
            : widget.avatarAsset;
    if (!mounted) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            IncomingCallAudioScreen(
          callerName: resolvedName,
          callerAvatar: resolvedAvatar,
          roomUrl: roomUrl,
          isOutgoing: true,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  Future<void> _openVideoCall() async {
    String? roomUrl;
    if (_isRealtimeChat) {
      try {
        roomUrl = await CallService.instance.startCall(
          peerUid: widget.peerUid!,
          peerName: widget.contactName,
          peerUsername: widget.peerUsername,
          peerPhotoUrl: widget.avatarAsset,
          isVideo: true,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal memulai video call: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }
    final resolvedName =
        (_peerProfile != null && _peerProfile!.name.trim().isNotEmpty)
            ? _peerProfile!.name
            : widget.contactName;
    final resolvedAvatar =
        (_peerProfile != null && _peerProfile!.photoUrl.trim().isNotEmpty)
            ? _peerProfile!.photoUrl
            : widget.avatarAsset;
    if (!mounted) return;
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            IncomingCallVideoScreen(
          callerName: resolvedName,
          callerAvatar: resolvedAvatar,
          roomUrl: roomUrl,
          isOutgoing: true,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        return Scaffold(
      backgroundColor: ThemeController.instance.isDarkMode
          ? const Color(0xFF25281E)
          : Colors.white,
      resizeToAvoidBottomInset: true,
      body: Container(
        decoration: BoxDecoration(
          gradient: ThemeController.instance.isDarkMode
              ? QcumberColors.darkModeGradient
              : const RadialGradient(
                  center: Alignment(0.85, -0.65),
                  radius: 1.35,
                  colors: [
                    Color(0xFFA5C895), // Gradient hijau lembut khas Figma Chat Room
                    Color(0xFFFFFFFF), // Memudar ke putih bersih
                  ],
                ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // 1. App Bar Chat Room Khas Figma
              _buildAppBar(),

              // 2. Daftar Pesan Percakapan (Pesan Teks & Pesan Gambar yang Langsung Muncul)
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    return _buildMessageBubble(msg, index);
                  },
                ),
              ),

              // 3. Bottom Input Bar Khas Figma (Paperclip di kiri + Ketik Pesan.. + Mic + Image di kanan)
              _buildInputBar(),
            ],
          ),
        ),
      ),
    );
      },
    );
  }

  void _openPeerProfile() {
    final uid = (widget.peerUid ?? '').trim();
    final name = (_peerProfile != null && _peerProfile!.name.trim().isNotEmpty)
        ? _peerProfile!.name
        : widget.contactName;
    final avatar =
        (_peerProfile != null && _peerProfile!.photoUrl.trim().isNotEmpty)
            ? _peerProfile!.photoUrl
            : widget.avatarAsset;
    final rawHandle = (_peerProfile?.username.trim().isNotEmpty == true)
        ? _peerProfile!.username.trim()
        : widget.peerUsername.trim();
    final handle = rawHandle.isNotEmpty
        ? (rawHandle.startsWith('@') ? rawHandle : '@$rawHandle')
        : '@${name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '')}';

    final creatorData = _peerProfile != null
        ? _peerProfile!.toCreatorMap()
        : <String, dynamic>{
            'uid': uid,
            'isRealUser': uid.isNotEmpty,
            'username': name,
            'handle': handle,
            'avatarUrl': avatar,
            'isVerified': false,
          };

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => UserProfilePage(
          creatorData: creatorData,
          showBackButton: true,
        ),
      ),
    );
  }

  /// App Bar Atas Chat Room Khas Figma
  Widget _buildAppBar() {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final headerColor = theme.primaryTextColor;
    final statusColor = isDark ? QcumberColors.limeGreen : const Color(0xFF165540);
    final isPeerActive = _peerProfile?.isEffectivelyOnline ?? false;
    final displayName =
        (_peerProfile != null && _peerProfile!.name.trim().isNotEmpty)
            ? _peerProfile!.name
            : widget.contactName;
    final displayAvatar =
        (_peerProfile != null && _peerProfile!.photoUrl.trim().isNotEmpty)
            ? _peerProfile!.photoUrl
            : widget.avatarAsset;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: Icon(
              Icons.chevron_left,
              size: 34,
              color: headerColor,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: GestureDetector(
              onTap: _openPeerProfile,
              behavior: HitTestBehavior.opaque,
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: UserAvatarImage(
                      imageUrl: displayAvatar,
                      size: 48,
                      backgroundColor: isDark
                          ? const Color(0xFF394631)
                          : const Color(0xFFD8E4D5),
                      iconColor: headerColor,
                      iconSize: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: headerColor,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (isPeerActive) ...[
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: statusColor,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              isPeerActive ? 'Aktif' : 'Tidak Aktif',
                              style: TextStyle(
                                fontSize: 13,
                                color: isPeerActive
                                    ? statusColor
                                    : theme.secondaryTextColor,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _buildCircleIconButton(
            icon: Icons.phone,
            onTap: _openAudioCall,
          ),
          const SizedBox(width: 8),
          _buildCircleIconButton(
            icon: Icons.videocam,
            onTap: _openVideoCall,
          ),
          const SizedBox(width: 8),
          _buildCircleIconButton(
            icon: Icons.more_vert,
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Menu Percakapan Lainnya'),
                  duration: Duration(seconds: 1),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCircleIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final isDark = ThemeController.instance.isDarkMode;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? const Color(0xFF394631) : const Color(0xFFE2EBE0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: 20,
          color: ThemeController.instance.primaryTextColor,
        ),
      ),
    );
  }

  /// Bubble Pesan Presisi Sesuai Figma (Riwayat Panggilan, Lokasi, Audio, Teks, Gambar, dan File)
  Widget _buildMessageBubble(ChatMessage msg, int index) {
    if (msg.isAudio) {
      final msgId = msg.id ?? 'voice_$index';
      final isPlaying = _playingVoiceId == msgId;
      final durationSec = msg.audioDuration ?? 0;
      final bubbleRadius = BorderRadius.only(
        topLeft: const Radius.circular(18),
        topRight: const Radius.circular(18),
        bottomLeft: Radius.circular(msg.isMe ? 18 : 3),
        bottomRight: Radius.circular(msg.isMe ? 3 : 18),
      );
      const barHeights = [8.0, 14.0, 20.0, 12.0, 18.0, 10.0, 16.0, 22.0, 13.0, 17.0, 11.0, 15.0];

      return Align(
        alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.74,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: msg.isMe
                ? const Color(0xFFB5DA78)
                : const Color(0xFFD5DBD8),
            borderRadius: bubbleRadius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () => _togglePlayVoiceNote(msg, msgId),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF165540),
                      ),
                      child: Icon(
                        isPlaying
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          for (final h in barHeights)
                            Container(
                              width: 3,
                              height: h,
                              margin: const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF165540).withValues(
                                  alpha: isPlaying ? 0.95 : 0.6,
                                ),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_formatDuration(durationSec)}  •  Pesan suara',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF165540).withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (msg.time.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  msg.time,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: const Color(0xFF165540).withValues(alpha: 0.65),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (msg.isCall) {
      final isVideo = msg.resolvedIsVideoCall;
      final callTitle = isVideo ? 'Panggilan video' : 'Panggilan suara';
      final directionLabel = msg.isMe ? 'Panggilan keluar' : 'Panggilan masuk';
      final subLabel = msg.time.isNotEmpty
          ? '$directionLabel  •  ${msg.time}'
          : directionLabel;
      final callRoomUrl = msg.resolvedCallRoomUrl;

      return Align(
        alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.74,
          ),
          decoration: BoxDecoration(
            color: msg.isMe
                ? const Color(0xFFB5DA78)
                : const Color(0xFFD5DBD8),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(msg.isMe ? 18 : 3),
              bottomRight: Radius.circular(msg.isMe ? 3 : 18),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () async {
                if (!msg.isMe && callRoomUrl != null) {
                  await CallService.instance.openMeeting(callRoomUrl);
                } else if (isVideo) {
                  await _openVideoCall();
                } else {
                  await _openAudioCall();
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF165540),
                      ),
                      child: Icon(
                        isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            callTitle,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF165540),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                msg.isMe
                                    ? Icons.call_made_rounded
                                    : Icons.call_received_rounded,
                                size: 13,
                                color: const Color(0xFF165540)
                                    .withValues(alpha: 0.75),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  subLabel,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    color: const Color(0xFF165540)
                                        .withValues(alpha: 0.78),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (msg.isLocation) {
      final lat = msg.latitude!;
      final lng = msg.longitude!;
      final locationTitle =
          (msg.locationName?.trim().isNotEmpty == true)
              ? msg.locationName!.trim()
              : (msg.text.trim().isNotEmpty ? msg.text.trim() : 'Lokasi Terpilih');
      final coordsText = '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
      final bubbleRadius = BorderRadius.only(
        topLeft: const Radius.circular(18),
        topRight: const Radius.circular(18),
        bottomLeft: Radius.circular(msg.isMe ? 18 : 3),
        bottomRight: Radius.circular(msg.isMe ? 3 : 18),
      );

      return Align(
        alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.74,
          ),
          decoration: BoxDecoration(
            color: msg.isMe
                ? const Color(0xFFB5DA78)
                : const Color(0xFFD5DBD8),
            borderRadius: bubbleRadius,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: bubbleRadius,
            child: InkWell(
              borderRadius: bubbleRadius,
              onTap: () {
                LocationPickerPage.openViewer(
                  context,
                  latitude: lat,
                  longitude: lng,
                  locationName: locationTitle,
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Preview Peta Mini OpenStreetMap (non-interaktif agar scroll chat lancar)
                    QcumberMiniOsmPreview(
                      latitude: lat,
                      longitude: lng,
                      height: 144,
                      borderRadius: 14,
                    ),
                    const SizedBox(height: 8),

                    // Nama Tempat / Alamat & Koordinat di bawah preview peta
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.86),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(
                              color: Color(0xFF165540),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  locationTitle,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF165540),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  coordsText,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF536947),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),

                    // Pintasan Buka Peta / Navigasi & Waktu
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.map_outlined,
                                size: 13,
                                color: Color(0xFF165540),
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                'Lihat Peta',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF165540),
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () async {
                                  final opened =
                                      await LocationPickerPage.openNavigation(
                                    latitude: lat,
                                    longitude: lng,
                                    locationName: locationTitle,
                                  );
                                  if (!opened && mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Tidak dapat membuka aplikasi navigasi',
                                        ),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  }
                                },
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.directions_outlined,
                                      size: 13,
                                      color: Color(0xFF165540),
                                    ),
                                    SizedBox(width: 3),
                                    Text(
                                      'Navigasi',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF165540),
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Text(
                            msg.time,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF536947),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final bool hasImage = msg.imageAsset != null && msg.imageAsset!.isNotEmpty;
    final bool hasFile = msg.fileName != null && msg.fileName!.isNotEmpty;

    final Widget bubbleContent = (!hasImage && !hasFile)
        ? IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (msg.text.isNotEmpty)
                  Text(
                    msg.text,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF165540),
                      height: 1.3,
                    ),
                  ),
                if (msg.time.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Text(
                      msg.time,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: const Color(0xFF165540).withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Gambar yang Langsung Tampil di Percakapan (ketuk untuk tampilan penuh)
              if (hasImage) ...[
                GestureDetector(
                  onTap: () {
                    final peerName = (_peerProfile != null &&
                            _peerProfile!.name.trim().isNotEmpty)
                        ? _peerProfile!.name
                        : widget.contactName;
                    final peerAvatar = (_peerProfile != null &&
                            _peerProfile!.photoUrl.trim().isNotEmpty)
                        ? _peerProfile!.photoUrl
                        : widget.avatarAsset;
                    FullPhotoViewerPage.openImage(
                      context,
                      imageUrl: msg.imageAsset!,
                      senderName: msg.isMe ? 'Anda' : peerName,
                      avatarUrl: msg.isMe
                          ? ApiService.currentUserPhotoUrl
                          : peerAvatar,
                      caption: msg.text,
                      timeAgo: msg.time,
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _buildImageWidget(msg.imageAsset!),
                  ),
                ),
                if (msg.text.isNotEmpty) const SizedBox(height: 6),
              ],

              // 2. Kartu File / Dokumen (ketuk untuk membuka PDF asli)
              if (hasFile) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _openPdfMessage(msg),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.picture_as_pdf_rounded,
                            color: Color(0xFF165540), size: 26),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                msg.fileName!,
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF165540),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (msg.fileSize != null && msg.fileSize! > 0)
                                Text(
                                  '${(msg.fileSize! / 1024).toStringAsFixed(1)} KB • Ketuk untuk buka',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10.5,
                                    color: const Color(0xFF536947),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],

              // 3. Teks Pesan
              if (msg.text.isNotEmpty && !hasFile)
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: hasImage ? 6 : 0,
                    vertical: hasImage ? 4 : 0,
                  ),
                  child: Text(
                    msg.text,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF165540),
                      height: 1.3,
                    ),
                  ),
                ),

              // Penanda waktu kecil
              if (msg.time.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(
                    top: 2,
                    left: hasImage ? 6 : 0,
                    right: hasImage ? 6 : 0,
                  ),
                  child: Align(
                    alignment: Alignment.bottomRight,
                    widthFactor: hasImage ? null : 1,
                    child: Text(
                      msg.time,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: const Color(0xFF165540).withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ),
            ],
          );

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.74,
        ),
        padding: hasImage
            ? const EdgeInsets.all(7)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: msg.isMe ? const Color(0xFFB5DA78) : const Color(0xFFD5DBD8),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(msg.isMe ? 18 : 3),
            bottomRight: Radius.circular(msg.isMe ? 3 : 18),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: bubbleContent,
      ),
    );
  }

  Widget _buildImageWidget(String path) {
    if (path.startsWith('data:image/')) {
      try {
        final commaIdx = path.indexOf(',');
        final b64 = commaIdx >= 0 ? path.substring(commaIdx + 1) : path;
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          width: double.infinity,
          height: 180,
          errorBuilder: (context, error, stackTrace) => Container(
            height: 150,
            color: Colors.black12,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image, size: 40, color: Color(0xFF165540)),
          ),
        );
      } catch (_) {}
    }
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        width: double.infinity,
        height: 180,
        errorBuilder: (context, error, stackTrace) => Container(
          height: 150,
          color: Colors.black12,
          alignment: Alignment.center,
          child: const Icon(Icons.image, size: 40, color: Color(0xFF165540)),
        ),
      );
    } else if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        width: double.infinity,
        height: 180,
        errorBuilder: (context, error, stackTrace) => Container(
          height: 150,
          color: Colors.black12,
          alignment: Alignment.center,
          child: const Icon(Icons.broken_image, size: 40, color: Color(0xFF165540)),
        ),
      );
    } else {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        width: double.infinity,
        height: 180,
        errorBuilder: (context, error, stackTrace) => Container(
          height: 150,
          color: Colors.black12,
          alignment: Alignment.center,
          child: const Icon(Icons.image, size: 40, color: Color(0xFF165540)),
        ),
      );
    }
  }

  /// Bottom Input Bar Sesuai 100% Figma: Ketik Pesan.. + Mic + Paperclip + Image
  Widget _buildInputBar() {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    final barBg = isDark ? const Color(0xFF181E15) : Colors.white;
    final barBorder = isDark ? const Color(0xFF82A86C) : const Color(0xFFC4D5C0);
    final iconColor = isDark ? QcumberColors.limeGreen : const Color(0xFF165540);
    final textColor = theme.primaryTextColor;
    final hintColor = isDark
        ? theme.secondaryTextColor.withValues(alpha: 0.72)
        : const Color(0xFF165540);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        6,
        16,
        MediaQuery.of(context).padding.bottom > 0
            ? MediaQuery.of(context).padding.bottom + 8
            : 16,
      ),
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: barBg,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: barBorder,
            width: 1.2,
          ),
        ),
        child: _isRecordingVoice
            ? Row(
                children: [
                  GestureDetector(
                    onTap: _cancelVoiceRecording,
                    child: const Padding(
                      padding: EdgeInsets.only(right: 10),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 24,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Merekam pesan suara  ${_formatDuration(_recordingSeconds)}',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  GestureDetector(
                    onTap: _stopAndSendVoiceNote,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: QcumberColors.primaryGreen,
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        size: 19,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  // 1. Icon Paperclip di Sisi Kiri (Memicu menu Attachment: Lokasi & Dokumen/Gambar)
                  GestureDetector(
                    onTap: _showAttachmentMenu,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 2, right: 8),
                      child: Icon(
                        Icons.attach_file_rounded,
                        size: 24,
                        color: iconColor,
                      ),
                    ),
                  ),

                  // 2. Kolom Input Teks di Tengah
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      onTap: () {
                        Future.delayed(const Duration(milliseconds: 250), () {
                          if (mounted) _scrollToBottom();
                        });
                      },
                      onSubmitted: (_) => _sendMessage(),
                      style: TextStyle(
                        fontSize: 15.5,
                        color: textColor,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Ketik Pesan..',
                        hintStyle: TextStyle(
                          fontSize: 15.5,
                          color: hintColor,
                          fontWeight: FontWeight.w400,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),

                  // 3. Sisi Kanan: Jika sudah mengetik minimal 1 huruf -> Pesawat Kertas Kirim;
                  //    Jika kosong -> Mic, Lokasi, Galeri
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _messageController,
                    builder: (context, value, _) {
                      final hasText = value.text.trim().isNotEmpty;
                      if (hasText) {
                        return GestureDetector(
                          onTap: _sendMessage,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: QcumberColors.primaryGreen,
                            ),
                            child: const Icon(
                              Icons.send_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                          ),
                        );
                      }

                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: _startVoiceRecording,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: Icon(
                                Icons.mic_none_rounded,
                                size: 24,
                                color: iconColor,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _sendLocationMessage,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: Icon(
                                Icons.location_on_outlined,
                                size: 24,
                                color: iconColor,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: _openGalleryImagePicker,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: Icon(
                                Icons.image_outlined,
                                size: 24,
                                color: iconColor,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
      ),
    );
  }
}
