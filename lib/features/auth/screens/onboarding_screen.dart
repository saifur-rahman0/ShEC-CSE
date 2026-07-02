import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ShEC_CSE/features/dashboard/screens/main_screen.dart';
import 'package:ShEC_CSE/features/auth/screens/auth_animated_screen.dart';
import 'package:ShEC_CSE/backend/services/notification_service.dart';

/// Shown on every fresh install or re-install (SharedPreferences clears on reinstall).
/// Triggered before login — shown to all new users.
class OnboardingScreen extends StatefulWidget {
  final bool isLoggedIn;
  const OnboardingScreen({super.key, this.isLoggedIn = false});

  static const String onboardingKey = 'onboarding_completed_v1';

  /// Check whether onboarding has been completed (call before routing in splash).
  static Future<bool> hasCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(onboardingKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _notificationsGranted = false;
  bool _isCompleting = false;

  late AnimationController _bgAnimController;
  late Animation<double> _bgAnim;

  final List<_OnboardingPage> _pages = [
    _OnboardingPage(
      title: 'Welcome to\nShEC Computer Club',
      subtitle:
          'Your all-in-one academic and community hub for the Department of Computer Science & Engineering.',
      icon: Icons.computer_rounded,
      gradient: [Color(0xFF6C63FF), Color(0xFF3B3DBF)],
      illustration: _OnboardingIllustration.welcome,
    ),
    _OnboardingPage(
      title: 'Track Your Academic\nProgress',
      subtitle:
          'Sync your official semester results, calculate CGPA, set targets, and visualize your academic journey with smart charts.',
      icon: Icons.analytics_rounded,
      gradient: [Color(0xFF11998E), Color(0xFF38EF7D)],
      illustration: _OnboardingIllustration.results,
    ),
    _OnboardingPage(
      title: 'Stay Updated with\nClub Activities',
      subtitle:
          'Access departmental and club notices, events, and programming contests — all in one place, even offline.',
      icon: Icons.campaign_rounded,
      gradient: [Color(0xFFFF6B6B), Color(0xFFFFE66D)],
      illustration: _OnboardingIllustration.notices,
    ),
    _OnboardingPage(
      title: 'Connect with Your\nCommunity',
      subtitle:
          'Chat with classmates, connect with alumni mentors, access curated study resources, and grow together.',
      icon: Icons.people_rounded,
      gradient: [Color(0xFF4776E6), Color(0xFF8E54E9)],
      illustration: _OnboardingIllustration.community,
    ),
    _OnboardingPage(
      title: "You're Almost Set!",
      subtitle:
          'Enable notifications to stay informed about important club announcements and events.',
      icon: Icons.notifications_active_rounded,
      gradient: [Color(0xFFfc4a1a), Color(0xFFf7b733)],
      illustration: _OnboardingIllustration.setup,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _bgAnimController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _bgAnim = CurvedAnimation(parent: _bgAnimController, curve: Curves.easeOut);
    _bgAnimController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _bgAnimController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _skipToEnd() {
    _pageController.animateToPage(
      _pages.length - 1,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _requestNotifications() async {
    try {
      await NotificationService.initialize();
      setState(() => _notificationsGranted = true);
    } catch (e) {
      setState(() => _notificationsGranted = false);
    }
  }

  Future<void> _completeOnboarding() async {
    if (_isCompleting) return;
    setState(() => _isCompleting = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(OnboardingScreen.onboardingKey, true);
    } catch (_) {}

    if (!mounted) return;

    Widget nextScreen;
    if (widget.isLoggedIn) {
      nextScreen = const HomeLayout();
    } else {
      nextScreen = const AuthAnimatedScreen();
    }

    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 800),
      pageBuilder: (_, anim, __) => nextScreen,
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeIn),
        child: child,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_currentPage];
    final isLastPage = _currentPage == _pages.length - 1;

    return Scaffold(
      body: Stack(
        children: [
          // Animated gradient background
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: page.gradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),

          // Decorative circles
          Positioned(
            top: -60,
            right: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.08),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            left: -40,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Skip button (not on last page)
                if (!isLastPage)
                  Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, right: 16),
                      child: TextButton(
                        onPressed: _skipToEnd,
                        child: const Text(
                          'Skip',
                          style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 48),

                // Page content
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    onPageChanged: (index) {
                      setState(() => _currentPage = index);
                      _bgAnimController
                        ..reset()
                        ..forward();
                    },
                    itemCount: _pages.length,
                    itemBuilder: (context, index) {
                      return _buildPage(context, _pages[index], index);
                    },
                  ),
                ),

                // Dots indicator
                _buildDotsIndicator(),
                const SizedBox(height: 24),

                // CTA Button
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    children: [
                      // Notification button on last page
                      if (isLastPage && !_notificationsGranted) ...[
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _requestNotifications,
                            icon: const Icon(Icons.notifications_outlined,
                                color: Colors.white),
                            label: const Text(
                              'Enable Notifications',
                              style: TextStyle(color: Colors.white),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                  color: Colors.white70, width: 1.5),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isCompleting ? null : _nextPage,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: page.gradient.first,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            elevation: 0,
                          ),
                          child: _isCompleting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : Text(
                                  isLastPage ? "Let's Go!" : 'Next',
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),

                      if (isLastPage) ...[
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _completeOnboarding,
                          child: const Text(
                            'Skip for now',
                            style: TextStyle(
                                color: Colors.white70, fontSize: 13),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(BuildContext context, _OnboardingPage page, int index) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Large illustration/icon
          AnimatedScale(
            scale: _currentPage == index ? 1.0 : 0.85,
            duration: const Duration(milliseconds: 400),
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.15),
              ),
              child: Icon(page.icon, size: 80, color: Colors.white),
            ),
          ),
          const SizedBox(height: 40),

          AnimatedOpacity(
            opacity: _currentPage == index ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 400),
            child: Column(
              children: [
                Text(
                  page.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  page.subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.white.withOpacity(0.85),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDotsIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(_pages.length, (index) {
        final isActive = index == _currentPage;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: isActive ? 24 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: isActive ? Colors.white : Colors.white38,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

class _OnboardingPage {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  final _OnboardingIllustration illustration;

  const _OnboardingPage({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.illustration,
  });
}

enum _OnboardingIllustration { welcome, results, notices, community, setup }
