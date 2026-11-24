import 'package:flutter/material.dart';

class RoadSignItem {
  final String category;
  final String title;
  final String meaning;
  final String action;
  final IconData icon;
  final Color badgeColor;

  const RoadSignItem({
    required this.category,
    required this.title,
    required this.meaning,
    required this.action,
    required this.icon,
    required this.badgeColor,
  });
}

class ManualScreen extends StatefulWidget {
  const ManualScreen({super.key});

  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

class _ManualScreenState extends State<ManualScreen> {
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Regulatory',
    'Warning',
    'Road Markings',
  ];

  static const List<RoadSignItem> _items = [
    RoadSignItem(
      category: 'Regulatory',
      title: 'Stop Sign',
      meaning: 'Mandatory full stop at the stop line or intersection.',
      action: 'Come to a complete stop, check left-right-left for traffic and pedestrians, and proceed only when clear.',
      icon: Icons.stop,
      badgeColor: Colors.redAccent,
    ),
    RoadSignItem(
      category: 'Regulatory',
      title: 'Give Way / Yield',
      meaning: 'Traffic on the intersecting road has priority.',
      action: 'Slow down, prepare to stop, and let cross-traffic or pedestrians pass before entering.',
      icon: Icons.change_history,
      badgeColor: Colors.redAccent,
    ),
    RoadSignItem(
      category: 'Regulatory',
      title: 'Speed Limit (60 km/h)',
      meaning: 'Maximum legal driving speed under normal road conditions.',
      action: 'Keep your speed at or below 60 km/h; slow down further in rain or heavy traffic.',
      icon: Icons.speed,
      badgeColor: Colors.redAccent,
    ),
    RoadSignItem(
      category: 'Regulatory',
      title: 'No Entry',
      meaning: 'Entry is prohibited for all vehicles in this direction.',
      action: 'Do not enter the lane or street; look for an alternate legal route.',
      icon: Icons.do_not_disturb_on,
      badgeColor: Colors.redAccent,
    ),
    RoadSignItem(
      category: 'Warning',
      title: 'Pedestrian Crossing Ahead',
      meaning: 'A crosswalk or high-foot-traffic zone is ahead.',
      action: 'Reduce speed, scan both sidewalks, and be ready to stop for pedestrians.',
      icon: Icons.directions_walk,
      badgeColor: Colors.amber,
    ),
    RoadSignItem(
      category: 'Warning',
      title: 'Sharp Curve Ahead',
      meaning: 'The road bends sharply ahead.',
      action: 'Brake gently before entering the curve, stay inside your lane, and accelerate smoothly exiting the turn.',
      icon: Icons.turn_sharp_right,
      badgeColor: Colors.amber,
    ),
    RoadSignItem(
      category: 'Warning',
      title: 'Slippery Road',
      meaning: 'The pavement may have reduced traction when wet.',
      action: 'Ease off the accelerator, increase following distance, and avoid sudden braking or sharp steering.',
      icon: Icons.water_drop,
      badgeColor: Colors.amber,
    ),
    RoadSignItem(
      category: 'Road Markings',
      title: 'Solid Double Yellow Line',
      meaning: 'Separates opposing lanes where overtaking is strictly prohibited.',
      action: 'Stay in your lane; never cross to overtake or make a U-turn.',
      icon: Icons.pause,
      badgeColor: Colors.orangeAccent,
    ),
    RoadSignItem(
      category: 'Road Markings',
      title: 'Broken White Line',
      meaning: 'Separates lanes moving in the same direction.',
      action: 'Lane changes and overtaking are allowed when the adjacent lane is clear and safe.',
      icon: Icons.more_vert,
      badgeColor: Colors.lightBlueAccent,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedCategory == 'All'
        ? _items
        : _items.where((item) => item.category == _selectedCategory).toList();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0B1020), Color(0xFF1A2540)],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        "LTO Driver's Manual",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Learn road signs, pavement markings, and proper driving actions.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final isSelected = category == _selectedCategory;
                    return ChoiceChip(
                      label: Text(category),
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() => _selectedCategory = category);
                      },
                      selectedColor: Colors.blueAccent,
                      backgroundColor: Colors.white10,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: item.badgeColor.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: item.badgeColor),
                            ),
                            child: Icon(
                              item.icon,
                              color: item.badgeColor,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white10,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        item.category,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'What it is: ${item.meaning}',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'What to do: ${item.action}',
                                  style: const TextStyle(
                                    color: Colors.lightGreenAccent,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}