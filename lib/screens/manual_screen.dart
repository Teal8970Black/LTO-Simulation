import 'package:flutter/material.dart';

import 'database_helper.dart';

class RoadSignItem {
  final String signId;
  final String signCode;
  final String category;
  final String title;
  final String meaning;
  final String action;
  final String penalties;
  final IconData icon;
  final Color badgeColor;
  final bool isRuleEntry;

  const RoadSignItem({
    required this.signId,
    required this.signCode,
    required this.category,
    required this.title,
    required this.meaning,
    required this.action,
    required this.penalties,
    required this.icon,
    required this.badgeColor,
    this.isRuleEntry = false,
  });
}

class ManualScreen extends StatefulWidget {
  const ManualScreen({super.key});

  @override
  State<ManualScreen> createState() => _ManualScreenState();
}

class _ManualScreenState extends State<ManualScreen> {
  String _selectedCategory = 'All';
  late Future<List<RoadSignItem>> _manualFuture;

  static const List<String> _categories = [
    'All',
    'Regulatory',
    'Warning',
    'Road Markings',
    'Rules & Fines',
  ];

  @override
  void initState() {
    super.initState();
    _manualFuture = _loadManualItemsFromDb();
  }

  Future<List<RoadSignItem>> _loadManualItemsFromDb() async {
    final signRows = await DatabaseHelper.instance
        .getAllTrafficSignsWithRules();
    final ruleRows = await DatabaseHelper.instance.getAllLtoRules();

    final List<RoadSignItem> items = [];

    // 1. Traffic Signs & Road Markings (shown in All, Regulatory, Warning, Road Markings)
    for (final row in signRows) {
      final String signId = (row['sign_id'] ?? '').toString();
      final String signCode = (row['sign_code'] ?? '').toString();
      final String category = (row['category'] ?? 'Regulatory').toString();
      final String name = (row['name'] ?? '').toString();
      final int demerit = (row['demerit_penalty'] as num?)?.toInt() ?? 10;
      final double fine = (row['fine_amount'] as num?)?.toDouble() ?? 1000.0;

      final String penaltyText =
          '-$demerit demerit pts • ₱${fine.toStringAsFixed(0)} LTO fine';

      items.add(
        _buildSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: name,
          penalties: penaltyText,
          fallbackMeaning: (row['rule_description'] ?? '').toString(),
        ),
      );
    }

    // 2. LTO Rules & Fines (shown in the "Rules & Fines" tab)
    for (final row in ruleRows) {
      final String ruleId = (row['rule_id'] ?? '').toString();
      final String title = (row['title'] ?? ruleId).toString();
      final String description = (row['description'] ?? '').toString();
      final String violationType = (row['violation_type'] ?? 'Traffic Rule')
          .toString();
      final int demerit = (row['demerit_penalty'] as num?)?.toInt() ?? 10;
      final double fine = (row['fine_amount'] as num?)?.toDouble() ?? 1000.0;

      items.add(
        RoadSignItem(
          signId: ruleId,
          signCode: violationType,
          category: 'Rules & Fines',
          title: title,
          meaning: description,
          action: '',
          penalties:
              '-$demerit demerit pts • ₱${fine.toStringAsFixed(0)} LTO fine',
          icon: Icons.gavel_rounded,
          badgeColor: Colors.redAccent,
          isRuleEntry: true,
        ),
      );
    }

    return items;
  }

  RoadSignItem _buildSignItem({
    required String signId,
    required String signCode,
    required String category,
    required String title,
    required String penalties,
    required String fallbackMeaning,
  }) {
    switch (signId) {
      case 'sign_stop':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'Mandatory full stop at the stop line or intersection.',
          action: 'Come to a complete stop for at least 2 seconds, check for pedestrians and cross-traffic, and proceed only when clear.',
          penalties: penalties,
          icon: Icons.stop,
          badgeColor: Colors.redAccent,
        );
      case 'sign_speed_limit':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'Maximum legal driving speed on this road segment.',
          action: 'Keep your speed at or below the posted limit (80 km/h on main avenues); slow down further in heavy traffic.',
          penalties: penalties,
          icon: Icons.speed,
          badgeColor: Colors.redAccent,
        );
      case 'sign_one_way':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning:
              'Traffic on this street moves in only one designated direction.',
          action: 'Follow the arrow direction shown on the sign; never enter or turn against the flow of one-way traffic.',
          penalties: penalties,
          icon: Icons.arrow_forward,
          badgeColor: Colors.redAccent,
        );
      case 'sign_no_u_turn':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'Making a 180-degree U-turn is strictly prohibited here.',
          action: 'Continue straight ahead and use a designated intersection or rotunda to reverse direction safely.',
          penalties: penalties,
          icon: Icons.u_turn_left,
          badgeColor: Colors.redAccent,
        );
      case 'sign_traffic_light':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'Controls right-of-way at busy intersections using Red, Yellow, and Green signals.',
          action: 'Stop behind the white line on Red, prepare to stop on Yellow, and proceed with caution on Green without blocking the yellow box.',
          penalties: penalties,
          icon: Icons.traffic,
          badgeColor: Colors.redAccent,
        );
      case 'sign_school_zone':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'Indicates a school zone ahead with children and pedestrians crossing.',
          action: 'Slow down immediately to 20 km/h or below, stay alert for students, and be ready to stop.',
          penalties: penalties,
          icon: Icons.school,
          badgeColor: Colors.amber,
        );
      case 'sign_pedestrian_crossing':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'A marked pedestrian crosswalk is ahead.',
          action: 'Reduce speed, scan both sidewalks, and yield right-of-way to any pedestrian crossing the lane.',
          penalties: penalties,
          icon: Icons.directions_walk,
          badgeColor: Colors.amber,
        );
      case 'marking_double_yellow':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'Separates opposing lanes where overtaking is strictly prohibited.',
          action: 'Stay inside your lane; never cross the double solid yellow line to overtake or counterflow.',
          penalties: penalties,
          icon: Icons.pause,
          badgeColor: Colors.orangeAccent,
        );
      case 'marking_solid_white':
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: 'Separates lanes moving in the same direction where lane changes are discouraged or prohibited.',
          action:
              'Maintain your current lane until a broken white line appears.',
          penalties: penalties,
          icon: Icons.vertical_align_center,
          badgeColor: Colors.lightBlueAccent,
        );
      default:
        return RoadSignItem(
          signId: signId,
          signCode: signCode,
          category: category,
          title: title,
          meaning: fallbackMeaning,
          action: 'Obey posted LTO traffic regulations at all times.',
          penalties: penalties,
          icon: Icons.signpost,
          badgeColor: Colors.amber,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  'Learn road signs, pavement markings, proper driving actions, and LTO rules & fines.',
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
                child: FutureBuilder<List>(
                  future: _manualFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.amber),
                      );
                    }
                    final allItems = snapshot.data ?? [];
                    final filtered = _selectedCategory == 'All'
                        ? allItems.where((item) => !item.isRuleEntry).toList()
                        : allItems
                              .where(
                                (item) => item.category == _selectedCategory,
                              )
                              .toList();
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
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
                                  color: item.badgeColor.withValues(
                                    alpha: 0.18,
                                  ),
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
                                            item.isRuleEntry
                                                ? item.title
                                                : '${item.title} (${item.signCode})',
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
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            item.isRuleEntry
                                                ? item.signCode
                                                : item.category,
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
                                      item.isRuleEntry
                                          ? 'Violation: ${item.meaning}'
                                          : 'What it is: ${item.meaning}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    if (!item.isRuleEntry &&
                                        item.action.isNotEmpty) ...[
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
                                    const SizedBox(height: 6),
                                    Text(
                                      'Penalties: ${item.penalties}',
                                      style: const TextStyle(
                                        color: Colors.orangeAccent,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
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
