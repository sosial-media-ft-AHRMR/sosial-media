import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:sosial_media/screens/chat_list_screen.dart';
import 'firebase/notification_service.dart';
import 'firebase/social_service.dart';
import 'mode_gelap_terang/theme_controller.dart';
import 'pembuatan_feed/feed_page.dart';
import 'pembuatan_feed/menambah_cerita.dart';
import 'profil/my_profile_page.dart';
import 'tampilan_utama/search_page.dart';
import 'theme/qcumber_colors.dart';
import 'widgets/floating_bottom_nav.dart';
import 'widgets/popups/menu_bar_drawer.dart';

/// MainScaffold yang menaungi 5 tab navigasi utama dan Floating Bottom Navigation Bar
class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<FeedPageState> _feedPageKey = GlobalKey<FeedPageState>();
  Timer? _presenceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SocialService.instance.syncAllUsersToApi();
    unawaited(SocialService.instance.setOnlineStatus(isOnline: true));
    _presenceTimer = Timer.periodic(const Duration(seconds: 60), (_) {
      unawaited(SocialService.instance.setOnlineStatus(isOnline: true));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.markMainUiReadyAndConsumePending();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(SocialService.instance.setOnlineStatus(isOnline: true));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(SocialService.instance.setOnlineStatus(isOnline: false));
    }
  }

  @override
  void dispose() {
    _presenceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(SocialService.instance.setOnlineStatus(isOnline: false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final isDark = ThemeController.instance.isDarkMode;
        return Scaffold(
          key: _scaffoldKey,
          backgroundColor:
              isDark ? const Color(0xFF10140E) : QcumberColors.white,
          drawer: MenuBarDrawer(
            onProfileTap: () => setState(() => _currentIndex = 4),
          ),
          body: Stack(
            children: [
              // 1. Konten Halaman sesuai Tab Aktif
              IndexedStack(
                index: _currentIndex,
                children: [
                  // Tab 0: Halaman Feed Beranda (Fixed Header tidak ikut ter-scroll)
                  FeedPage(key: _feedPageKey, scaffoldKey: _scaffoldKey),

                  // Tab 1: Halaman Pencarian (Aktif Penuh Sesuai Figma Searching.png)
                  SearchPage(),

                  // Tab 2: Buat Postingan Baru
                  _buildPlaceholderPage(
                    title: 'Buat Postingan Baru',
                    icon: Icons.add_photo_alternate_rounded,
                    description: 'Bagikan momen segar hari ini kepada teman-teman',
                    actionButtonText: 'Mulai Buat Postingan',
                    onActionPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NewSlicePage(),
                        ),
                      );
                    },
                  ),

                  // Tab 3: Pesan & Obrolan (Terintegrasi Penuh dengan Fitur Chat & Telepon)
                  ChatListScreen(showBottomNav: false),

                  // Tab 4: Profil Saya (Sesuai Desain Figma My Profile.png)
                  MyProfilePage(showBackButton: false),
                ],
              ),

              // 2. Floating Bottom Navigation Bar (Mengambang di Atas Konten)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: FloatingBottomNav(
                  currentIndex: _currentIndex,
                  onTabSelected: (index) {
                    if (index == 2) {
                      // Tombol Tambah (+) langsung membuka alur New Slice (cerita & postingan) sesuai Figma
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NewSlicePage(),
                        ),
                      );
                    } else {
                      setState(() {
                        _currentIndex = index;
                      });
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }


  /// Placeholder untuk tab selain Feed dan Search
  Widget _buildPlaceholderPage({
    required String title,
    required IconData icon,
    required String description,
    String? actionButtonText,
    VoidCallback? onActionPressed,
  }) {
    final theme = ThemeController.instance;
    final isDark = theme.isDarkMode;
    return Container(
      decoration: BoxDecoration(
        gradient: theme.pageGradient,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E271B) : const Color(0xFFF0FDF4),
                shape: BoxShape.circle,
                border: Border.all(
                  color: QcumberColors.cucumberGreen.withValues(alpha: 0.4),
                  width: 2,
                ),
              ),
              child: Icon(icon, size: 40, color: theme.primaryTextColor),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: theme.primaryTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: theme.secondaryTextColor,
              ),
            ),
            if (actionButtonText != null && onActionPressed != null) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: onActionPressed,
                icon: const Icon(Icons.add, color: Colors.white),
                label: Text(
                  actionButtonText,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: QcumberColors.primaryGreen,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
