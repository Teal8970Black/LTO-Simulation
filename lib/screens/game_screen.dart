import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../game/driving_game.dart';
import '../coponents/scenarios.dart';
import 'package:appdev_final/main_menu.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final Pseudo3DTiledSimulator _game;

  @override
  void initState() {
    super.initState();
    _game = Pseudo3DTiledSimulator();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget<Pseudo3DTiledSimulator>(
        game: _game,
        overlayBuilderMap: {
          'ExamResultOverlay': (context, game) {
            final ScenarioManager manager = game.drivingSim.scenarioManager;
            final bool passed = manager.isExamPassed;
            final String avgText = manager.finalAverageScore.toStringAsFixed(1);

            return Container(
              color: Colors.black.withValues(alpha: 0.78),
              child: Center(
                child: Container(
                  width: 440,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2C),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: passed ? Colors.greenAccent : Colors.redAccent,
                      width: 2.5,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        passed ? Icons.verified_rounded : Icons.cancel_rounded,
                        size: 56,
                        color: passed ? Colors.greenAccent : Colors.redAccent,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        passed ? 'CONGRATULATIONS! PASSED' : 'EXAM FAILED',
                        style: TextStyle(
                          color: passed ? Colors.greenAccent : Colors.redAccent,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Final Average Score: $avgText / 100',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Breakdown of all 4 scenario scores
                      ...manager.activeQuests.map((q) {
                        final int s = q.recordedScore ?? 0;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  q.scenario.title,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                (s <= 60 || q.isFailed) ? '$s (Failed)' : '$s',
                                style: TextStyle(
                                  color: s >= 80
                                      ? Colors.greenAccent
                                      : (s >= 60
                                          ? Colors.amberAccent
                                          : Colors.redAccent),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 22),
                      if (passed)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.greenAccent,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const MainMenu(),
                                ),
                                (route) => false,
                              );
                            },
                            child: const Text(
                              'BACK TO MAIN MENU',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: () => game.resetExam(),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text(
                              'REPEAT EXAM (NEW QUESTS)',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        },
      ),
    );
  }
}
