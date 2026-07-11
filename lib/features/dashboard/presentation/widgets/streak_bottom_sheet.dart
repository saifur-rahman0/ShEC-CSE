import 'package:flutter/material.dart';
import 'package:ShEC_CSE/features/profile/models/profile_state.dart';
import 'package:intl/intl.dart';
import 'package:confetti/confetti.dart';

class StreakBottomSheet extends StatefulWidget {
  final ProfileData profile;
  
  const StreakBottomSheet({super.key, required this.profile});

  static void show(BuildContext context, ProfileData profile) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StreakBottomSheet(profile: profile),
    );
  }

  @override
  State<StreakBottomSheet> createState() => _StreakBottomSheetState();
}

class _StreakBottomSheetState extends State<StreakBottomSheet> {
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    // Play confetti if the user has an active streak (streakCount > 0)
    if (widget.profile.streakCount > 0) {
      _confettiController.play();
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final int streakCount = widget.profile.streakCount;
    final bool hasStreak = streakCount > 0;
    
    // Determine the color/emoji based on streak
    Color streakColor = Colors.grey;
    String streakEmoji = '🌱';
    String streakTitle = 'Start your streak!';
    
    if (streakCount >= 100) {
      streakColor = Colors.purple;
      streakEmoji = '👑';
      streakTitle = 'Legendary Streak!';
    } else if (streakCount >= 30) {
      streakColor = Colors.red;
      streakEmoji = '🔥';
      streakTitle = 'On Fire!';
    } else if (streakCount >= 7) {
      streakColor = Colors.orange;
      streakEmoji = '✨';
      streakTitle = 'Going Strong!';
    } else if (streakCount > 0) {
      streakColor = Colors.amber;
      streakEmoji = '👍';
      streakTitle = 'Good Start!';
    }

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 32),
              
              // Visual Indicator
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: streakColor.withOpacity(0.1),
                    ),
                  ),
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: streakColor.withOpacity(0.2),
                    ),
                  ),
                  Text(
                    streakEmoji,
                    style: const TextStyle(fontSize: 48),
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
              
              Text(
                streakTitle,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: streakColor,
                ),
              ),
              
              const SizedBox(height: 8),
              
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$streakCount',
                    style: TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    streakCount == 1 ? 'Day' : 'Days',
                    style: TextStyle(
                      fontSize: 20,
                      color: colors.onSurface.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
              
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceVariant.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: colors.primary, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'How it works',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Open the app every day to keep your streak alive. If you miss a day, your streak will reset to 0.',
                      style: TextStyle(
                        fontSize: 14,
                        color: colors.onSurfaceVariant,
                        height: 1.4,
                      ),
                    ),
                    if (hasStreak && widget.profile.streakUpdated != null) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 8),
                      Text(
                        'Last updated: ${DateFormat('MMMM d, yyyy').format(widget.profile.streakUpdated!)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.onSurfaceVariant.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Got it', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        ConfettiWidget(
          confettiController: _confettiController,
          blastDirectionality: BlastDirectionality.explosive,
          shouldLoop: false,
          colors: const [
            Colors.green,
            Colors.blue,
            Colors.pink,
            Colors.orange,
            Colors.purple
          ],
        ),
      ],
    );
  }
}
