import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sosial_media/screens/incoming_call_audio_screen.dart';
import 'package:sosial_media/screens/incoming_call_video_screen.dart';
import 'package:sosial_media/theme/qcumber_colors.dart';
import 'package:sosial_media/screens/kirim_gambar.dart';
import 'package:sosial_media/widgets/popups/dokumen_gambar_sheet.dart';

/// Model pesan dalam ruang percakapan
class ChatMessage {
  final String text;
  final bool isMe;
  final String time;
  final String? imageAsset;
  final String? fileName;

  const ChatMessage({
    required this.text,
    required this.isMe,
    required this.time,
    this.imageAsset,
    this.fileName,
  });
}

class ChatRoomScreen extends StatefulWidget {
  final String contactName;
  final String avatarAsset;

  const ChatRoomScreen({
    super.key,
    this.contactName = 'shawn',
    this.avatarAsset = 'assets/images/Shawn PP.jpg',
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();

  // Koleksi 11 gambar aset lokal untuk kisi 4 kolom "semua gambar"
  final List<String> _galleryAssets = const [
    'assets/images/Shawn (Post).jpg',
    'assets/feed/cake_swan.png',
    'assets/images/thv (post).jpg',
    'assets/images/Peter (Post).jpg',
    'assets/images/Burning.jpg',
    'assets/images/Alexumber (post 1).jpg',
    'assets/images/Your.Idol (Post).jpg',
    'assets/feed/alexumber_post1.jpg',
    'assets/feed/alexumber_post2.jpg',
    'assets/feed/alexumber_post3.jpg',
    'assets/feed/alexumber_post4.jpg',
  ];

  // Daftar pesan percakapan asli sesuai desain Figma
  late List<ChatMessage> _messages;

  @override
  void initState() {
    super.initState();
    _messages = [
      const ChatMessage(
        text: 'Hai, Alex!',
        isMe: false,
        time: '01.00',
      ),
      const ChatMessage(
        text: 'Halo, Shawn!',
        isMe: true,
        time: '01.01',
      ),
      const ChatMessage(
        text: 'How are you?',
        isMe: false,
        time: '01.02',
      ),
    ];
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Menampilkan Pop Up "Dokumen/gambar" (Sesuai 100% Desain Figma)
  Future<void> _showDokumenGambarPopup() async {
    final option = await DokumenGambarSheet.show(context);
    if (!mounted || option == null) return;

    if (option == 'pdf') {
      _sendFileMessage('Proposal_Proyek_Qcumber.pdf');
    } else if (option == 'foto') {
      final result = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(
          builder: (context) => KirimGambarScreen(
            contactName: widget.contactName,
            avatarAsset: widget.avatarAsset,
            initialImage: "assets/images/Men's photo selfie.jpg",
            initialCaption: "Ini foto yang kemarin kita bahas 📸",
          ),
        ),
      );

      if (result != null && mounted) {
        final String? image = result['image'] as String?;
        final String caption = (result['caption'] as String?) ?? '';
        if (image != null && image.isNotEmpty) {
          _sendImage(image, caption: caption);
        }
      }
    }
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        ChatMessage(
          text: text,
          isMe: true,
          time: TimeOfDay.now().format(context),
        ),
      );
      _messageController.clear();
    });

    _scrollToBottom();
  }

  /// Mengirim foto langsung ke dalam percakapan (muncul gelembung gambar)
  void _sendImage(String path, {String caption = ''}) {
    setState(() {
      _messages.add(
        ChatMessage(
          text: caption,
          imageAsset: path,
          isMe: true,
          time: TimeOfDay.now().format(context),
        ),
      );
    });

    _scrollToBottom();
  }

  /// Mengirim file dokumen langsung ke dalam percakapan
  void _sendFileMessage(String fileName) {
    setState(() {
      _messages.add(
        ChatMessage(
          text: 'Mengirim file: $fileName',
          isMe: true,
          time: TimeOfDay.now().format(context),
          fileName: fileName,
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

  void _takeCameraPhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
      if (photo != null) {
        _sendImage(photo.path);
      }
    } catch (_) {
      // Jika kamera fisik tidak aktif di emulator, kirimkan foto default
      _sendImage(_galleryAssets[1]);
    }
  }

  void _pickGalleryFile() async {
    try {
      final XFile? photo = await _picker.pickImage(source: ImageSource.gallery);
      if (photo != null) {
        _sendImage(photo.path);
      } else {
        _sendFileMessage('Dokumen_Qcumber.pdf');
      }
    } catch (_) {
      _sendFileMessage('Dokumen_Qcumber.pdf');
    }
  }

  void _openAudioCall() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            IncomingCallAudioScreen(
          callerName: widget.contactName,
          callerAvatar: widget.avatarAsset,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  void _openVideoCall() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            IncomingCallVideoScreen(
          callerName: widget.contactName,
          callerAvatar: widget.avatarAsset,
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
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false, // Menghindari dorongan keyboard otomatis
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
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
                    return _buildMessageBubble(msg);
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
  }

  /// App Bar Atas Chat Room Khas Figma
  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.chevron_left,
              size: 34,
              color: Color(0xFF165540),
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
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
            child: ClipOval(
              child: Image.asset(
                widget.avatarAsset,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFFD8E4D5),
                    child: const Icon(
                      Icons.person,
                      color: Color(0xFF165540),
                      size: 28,
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.contactName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF165540),
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF165540), // Titik online hijau Figma
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Online',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF165540),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ],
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFFE2EBE0),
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
          color: const Color(0xFF165540),
        ),
      ),
    );
  }

  /// Bubble Pesan Presisi Sesuai Figma (Teks, Gambar Langsung Muncul, dan File)
  Widget _buildMessageBubble(ChatMessage msg) {
    final bool hasImage = msg.imageAsset != null && msg.imageAsset!.isNotEmpty;
    final bool hasFile = msg.fileName != null && msg.fileName!.isNotEmpty;

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.74,
        ),
        padding: hasImage
            ? const EdgeInsets.all(7)
            : const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Gambar yang Langsung Tampil di Percakapan
            if (hasImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: _buildImageWidget(msg.imageAsset!),
              ),
              if (msg.text.isNotEmpty) const SizedBox(height: 6),
            ],

            // 2. Kartu File / Dokumen
            if (hasFile) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.insert_drive_file_rounded,
                        color: Color(0xFF165540), size: 26),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        msg.fileName!,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF165540),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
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
            Padding(
              padding: EdgeInsets.only(
                top: 2,
                left: hasImage ? 6 : 0,
                right: hasImage ? 6 : 0,
              ),
              child: Align(
                alignment: Alignment.bottomRight,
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
        ),
      ),
    );
  }

  Widget _buildImageWidget(String path) {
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
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: const Color(0xFFC4D5C0),
            width: 1.2,
          ),
        ),
        child: Row(
          children: [
            // 1. Icon Paperclip di Sisi Kiri (Memicu Pop-up Dokumen/gambar sesuai Figma)
            GestureDetector(
              onTap: _showDokumenGambarPopup,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.only(left: 2, right: 8),
                child: Icon(
                  Icons.attach_file_rounded,
                  size: 24,
                  color: Color(0xFF165540),
                ),
              ),
            ),

            // 2. Kolom Input Teks di Tengah
            Expanded(
              child: TextField(
                controller: _messageController,
                onSubmitted: (_) => _sendMessage(),
                style: const TextStyle(
                  fontSize: 15.5,
                  color: Color(0xFF165540),
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  hintText: 'Ketik Pesan..',
                  hintStyle: TextStyle(
                    fontSize: 15.5,
                    color: Color(0xFF165540),
                    fontWeight: FontWeight.w400,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),

            // 3. Icon Mic
            GestureDetector(
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Perekam Suara Aktif'),
                    backgroundColor: QcumberColors.primaryGreen,
                    duration: Duration(seconds: 1),
                  ),
                );
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 5),
                child: Icon(
                  Icons.mic_none_rounded,
                  size: 24,
                  color: Color(0xFF165540),
                ),
              ),
            ),

            // 4. Icon Image (Juga dapat memicu Pop-up Dokumen/gambar / Galeri)
            GestureDetector(
              onTap: _showDokumenGambarPopup,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 5),
                child: Icon(
                  Icons.image_outlined,
                  size: 24,
                  color: Color(0xFF165540),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Panel Bawah "semua gambar" Sesuai 100% Figma
  /// Ketika foto diklik, GAMBAR LANGSUNG TERKIRIM DAN MUNCUL DI PERCAKAPAN
  Widget _buildGalleryPanel() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFFE5EFE2), // Warna latar sage lembut Figma
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 14,
        bottom: MediaQuery.of(context).padding.bottom > 0
            ? MediaQuery.of(context).padding.bottom + 8
            : 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Teks "semua gambar"
          Text(
            'semua gambar',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF165540),
            ),
          ),
          const SizedBox(height: 12),

          // Grid 4 Kolom: 1 Slot Kamera + 11 Slot Foto yang Langsung Kirim Gambar
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.0,
            ),
            itemCount: 12,
            itemBuilder: (context, index) {
              if (index == 0) {
                // Slot 1: Kamera (Jepret foto & langsung tampil di chat)
                return GestureDetector(
                  onTap: _takeCameraPhoto,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFDEEBCE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.camera_alt_outlined,
                        size: 28,
                        color: Color(0xFF165540),
                      ),
                    ),
                  ),
                );
              }

              // Slot 2 - 12: Foto Galeri (Klik untuk LANGSUNG MUNCULKAN GAMBAR DI CHAT)
              final assetIndex = (index - 1) % _galleryAssets.length;
              final asset = _galleryAssets[assetIndex];

              return GestureDetector(
                onTap: () {
                  _sendImage(asset);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFDEEBCE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.photo_library_outlined,
                      size: 26,
                      color: const Color(0xFF165540).withValues(alpha: 0.9),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
