import 'package:flutter/material.dart';

import 'screens/game_screen.dart';
import 'screens/tutorial.dart';
import 'screens/manual_screen.dart';
import 'screens/progress_screen.dart';
import 'screens/settings_screen.dart';

class MainMenu extends StatelessWidget {
  final String username;
  const MainMenu({super.key, required this.username});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: SizedBox(
              width: screenWidth > 600 ? 500 : screenWidth * 0.9,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.directions_car,
                      size: 100,
                      color: Colors.orange,
                    ),

                    const SizedBox(height: 15),

                    // const Text(
                    //   "LTO Drive Simulator",
                    //   textAlign: TextAlign.center,
                    //   style: TextStyle(
                    //     color: Colors.white,
                    //     fontSize: 32,
                    //     fontWeight: FontWeight.bold,
                    //   ),
                    // ),

                    // const SizedBox(height: 10),

                    // const Text(
                    //   "Learn. Drive. Pass.",
                    //   style: TextStyle(color: Colors.grey, fontSize: 16),
                    // ),

                    // const SizedBox(height: 50),
                    Text(
                      'Welcome, $username!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Choose where you want to begin',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),


                    SizedBox(height: 24), 

                    _menuButton(
                      context,
                      text: "START DRIVING",
                      icon: Icons.play_arrow,
                      color: Colors.green,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                GameScreen(username: username),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 15),

                    _menuButton(
                      context,
                      text: "Tutorial",
                      icon: Icons.menu_book,
                      color: Colors.purple,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SimpleSlideshow(),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 15),

                    _menuButton(
                      context,
                      text: "TRAFFIC SIGNS",
                      icon: Icons.menu_book,
                      color: Colors.blue,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ManualScreen(),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 15),

                    _menuButton(
                      context,
                      text: "PROGRESS",
                      icon: Icons.emoji_events,
                      color: Colors.amber,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                ProgressScreen(username: username),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 15),

                    _menuButton(
                      context,
                      text: "SETTINGS",
                      icon: Icons.settings,
                      color: Colors.grey,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SettingsScreen(username: username),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 30),

                    const Text(
                      "⚠ Drive Responsibly ⚠",
                      style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 10),

                    const Text(
                      '"NAKAKAINIS KA EH! 😠😠"',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuButton(
    BuildContext context, {
    required String text,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 60,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(
          text,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }
}
