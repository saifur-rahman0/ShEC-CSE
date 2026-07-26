// lib/screens/splash_screen.dart

import 'package:flutter/material.dart';
import 'package:ShEC_CSE/features/dashboard/screens/main_screen.dart';
import 'package:ShEC_CSE/features/auth/screens/auth_animated_screen.dart';
import 'package:ShEC_CSE/features/auth/screens/pending_approval_screen.dart';
import 'package:ShEC_CSE/features/auth/screens/onboarding_screen.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:ShEC_CSE/features/permissions/services/permissions_service.dart';

import '../../../backend/services/auth_service.dart';

enum GifSize { small, medium, large, custom }

class SplashScreen extends StatefulWidget {
  final bool isLoggedIn; // Receives the login status from main.dart
  const SplashScreen({super.key, required this.isLoggedIn});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isExiting = false;

  @override
  void initState() {
    super.initState();
    _startExitTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Precache GIF to eliminate frame drop / lag during initial decode
    precacheImage(
      const AssetImage('assets/branding/SEC CPC animated logo.gif'),
      context,
    );
  }

  Future<void> _startExitTimer() async {
    // 1. Pre-fetch profile/permissions asynchronously with tight timeout so slow network never hangs app launch
    final profileFetch = () async {
      if (widget.isLoggedIn && currentProfile.value.id.isEmpty) {
        try {
          await AuthService.fetchCurrentUserProfile()
              .timeout(const Duration(milliseconds: 1200));
        } catch (e) {
          debugPrint('Splash profile fetch error/timeout: $e');
        }
      } else if (widget.isLoggedIn && currentProfile.value.id.isNotEmpty) {
        try {
          await PermissionsService.loadCurrentPermissions(currentProfile.value)
              .timeout(const Duration(milliseconds: 1200));
        } catch (e) {
          debugPrint('Splash permissions fetch error/timeout: $e');
        }
      }
    }();

    final onboardingCheck = OnboardingScreen.hasCompleted();

    // 2. Smooth 1600ms GIF display timer
    await Future.delayed(const Duration(milliseconds: 1600));

    // Ensure async tasks complete or fallback cleanly without hanging
    final results = await Future.wait([
      profileFetch,
      onboardingCheck,
    ]).timeout(
      const Duration(milliseconds: 300),
      onTimeout: () => [null, true],
    );

    final bool onboardingDone = (results[1] as bool?) ?? true;

    if (!mounted) return;

    // 3. Fast 150ms fade out
    setState(() {
      _isExiting = true;
    });

    await Future.delayed(const Duration(milliseconds: 150));

    _navigateToNext(onboardingDone);
  }

  Future<void> _navigateToNext(bool onboardingDone) async {
    if (!mounted) return;

    if (!onboardingDone) {
      // Show onboarding wizard on fresh install / re-install
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, anim, __) =>
            OnboardingScreen(isLoggedIn: widget.isLoggedIn),
        transitionsBuilder: (_, anim, __, child) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeIn),
          child: child,
        ),
      ));
      return;
    }

    Widget nextScreen;
    if (widget.isLoggedIn && currentProfile.value.id.isNotEmpty) {
      if (!currentProfile.value.isApproved) {
        nextScreen = const PendingApprovalScreen();
      } else {
        nextScreen = const HomeLayout();
      }
    } else {
      nextScreen = const AuthAnimatedScreen();
    }

    // Fast & Smooth Cross-Fade to App
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeIn),
            child: child,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF), // Seamless background matching 740x464 GIF
      body: SizedBox.expand(
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: _isExiting ? 0.0 : 1.0,
          child: Center(
            child: AspectRatio(
              aspectRatio: 740 / 464, // Native 740x464 GIF dimensions ratio
              child: Image.asset(
                'assets/branding/SEC CPC animated logo.gif',
                width: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }
}