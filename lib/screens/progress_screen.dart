import 'dart:convert';

import 'package:flutter/material.dart';

import 'database_helper.dart';

class ProgressScreen extends StatefulWidget {
  final String username;

  const ProgressScreen({super.key, required this.username});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late Future<List<Map<String, dynamic>>> _resultsFuture;

  @override
  void initState() {
    super.initState();
    _loadResults();
  }

  void _loadResults() {
    setState(() {
      _resultsFuture = DatabaseHelper.instance.getExamResultsForUser(
        widget.username,
      );
    });
  }

  String _formatDate(String isoString) {
    final dt = DateTime.tryParse(isoString);
    if (dt == null) return isoString;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} • $hour:$min $period';
  }

  List<String> _parseLegacyViolations(dynamic raw) {
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw.toString());
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {}
    return [];
  }

  String _formatScenarioTitle(String rawId, String? joinedName) {
    if (joinedName != null &&
        joinedName.trim().isNotEmpty &&
        joinedName != rawId) {
      return joinedName;
    }
    switch (rawId) {
      case 'zone_intersection':
        return 'Navigating Your First Busy Intersection';
      case 'zone_expressway':
        return 'Merging onto an Expressway';
      case 'zone_overtaking':
        return 'Overtaking Safely on a Two-Lane Provincial Road';
      case 'zone_rotunda':
        return 'Approaching a Rotunda (Roundabout)';
      case 'zone_school_pedestrian':
        return 'Driving Through a School & Pedestrian Zone';
      case 'zone_roadworks':
        return 'Navigating Road Construction (Roadworks)';
      case 'zone_parking':
        return 'Finding a Legal Place to Park or Drop Off';
      case 'zone_multilane':
        return 'Sharing Multi-Lane City Avenues';
      case 'zone_narrow_bridge':
        return 'Crossing Narrow Bridges & Two-Way Transitions';
      case 'zone_railroad':
        return 'Approaching a Railroad Crossing';
      case 'free_roam':
        return 'General City Driving';
      default:
        return rawId.replaceAll('_', ' ').toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      appBar: AppBar(
        title: Text('${widget.username}\'s Driving Progress'),
        backgroundColor: const Color(0xFF111625),
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _resultsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.amber),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Error loading progress: ${snapshot.error}',
                style: const TextStyle(color: Colors.redAccent),
              ),
            );
          }

          final results = snapshot.data ?? [];

          if (results.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.emoji_events_outlined,
                      size: 80,
                      color: Colors.white24,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No Exam Records Yet',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Complete a driving exam in the simulator to see your scores and LTO passing status here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, fontSize: 14),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.directions_car),
                      label: const Text('Back to Main Menu'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final int totalAttempts = results.length;
          final int passedCount = results
              .where((r) => (r['passed'] ?? 0) == 1)
              .length;
          final int bestScore = results
              .map((r) => (r['score'] as num?)?.toInt() ?? 0)
              .reduce((a, b) => a > b ? a : b);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.symmetric(
                      vertical: 16,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF242B3D),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _statItem(
                          'ATTEMPTS',
                          '$totalAttempts',
                          Colors.lightBlueAccent,
                        ),
                        _statItem(
                          'BEST SCORE',
                          '$bestScore / 100',
                          Colors.amber,
                        ),
                        _statItem(
                          'PASSED',
                          '$passedCount / $totalAttempts',
                          Colors.greenAccent,
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      itemCount: results.length,
                      itemBuilder: (context, index) {
                        final row = results[index];
                        final int attemptId = (row['id'] as num?)?.toInt() ?? 0;
                        final int score = (row['score'] as num?)?.toInt() ?? 0;
                        final bool passed = (row['passed'] ?? 0) == 1;
                        final String dateStr = _formatDate(
                          (row['played_at'] ?? '').toString(),
                        );
                        final List<String> legacyViolations =
                            _parseLegacyViolations(row['violations']);

                        return Card(
                          color: const Color(0xFF232323),
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: passed
                                  ? Colors.green.withValues(alpha: 0.4)
                                  : Colors.redAccent.withValues(alpha: 0.4),
                            ),
                          ),
                          child: ExpansionTile(
                            tilePadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            leading: CircleAvatar(
                              backgroundColor: passed
                                  ? Colors.green.withValues(alpha: 0.2)
                                  : Colors.redAccent.withValues(alpha: 0.2),
                              child: Icon(
                                passed ? Icons.check_circle : Icons.cancel,
                                color: passed
                                    ? Colors.greenAccent
                                    : Colors.redAccent,
                              ),
                            ),
                            title: Row(
                              children: [
                                Text(
                                  'Score: $score / 100',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 17,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: passed
                                        ? Colors.green
                                        : Colors.redAccent,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    passed ? 'PASSED' : 'FAILED',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                dateStr,
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            children: [
                              _AttemptViolationsSection(
                                attemptId: attemptId,
                                legacyViolations: legacyViolations,
                                formatScenarioTitle: _formatScenarioTitle,
                                formatDate: _formatDate,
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
          );
        },
      ),
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _AttemptViolationsSection extends StatefulWidget {
  final int attemptId;
  final List legacyViolations;
  final String Function(String rawId, String? joinedName) formatScenarioTitle;
  final String Function(String iso) formatDate;
  const _AttemptViolationsSection({
    required this.attemptId,
    required this.legacyViolations,
    required this.formatScenarioTitle,
    required this.formatDate,
  });
  @override
  State<_AttemptViolationsSection> createState() =>
      _AttemptViolationsSectionState();
}

class _AttemptViolationsSectionState extends State<_AttemptViolationsSection> {
  late Future<List<Map<String, dynamic>>> _logsFuture;
  @override
  void initState() {
    super.initState();
    _logsFuture = DatabaseHelper.instance.getViolationLogsForAttempt(
      widget.attemptId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _logsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.amber,
                ),
              ),
            ),
          );
        }
        final logs = snapshot.data ?? [];
        if (logs.isNotEmpty) {
          final Map<String, List<Map<String, dynamic>>> groupedByTask = {};
          final Set seenRuleIdsOverall = {};
          for (final log in logs) {
            final String scenarioId = (log['scenario_id'] ?? 'free_roam')
                .toString();
            final String scenarioTitle = widget.formatScenarioTitle(
              scenarioId,
              log['scenario_name']?.toString(),
            );
            final String ruleId = (log['rule_id'] ?? '').toString();
            seenRuleIdsOverall.add(ruleId);
            groupedByTask.putIfAbsent(scenarioTitle, () => []);
            final alreadyInTask = groupedByTask[scenarioTitle]!.any(
              (existing) => existing['rule_id'] == ruleId,
            );
            if (!alreadyInTask) {
              groupedByTask[scenarioTitle]!.add(log);
            }
          }
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(color: Colors.white12),
                Text(
                  'Violation Logs:',
                  style: const TextStyle(
                    color: Colors.orangeAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                ...groupedByTask.entries.map((entry) {
                  final String taskTitle = entry.key;
                  final List<Map<String, dynamic>> taskLogs = entry.value;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1F2E),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.route_rounded,
                              size: 16,
                              color: Colors.lightBlueAccent,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Scenario: $taskTitle',
                                style: const TextStyle(
                                  color: Colors.lightBlueAccent,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...taskLogs.map((item) {
                          final String ruleTitle =
                              (item['rule_title'] ?? item['rule_id'] ?? '')
                                  .toString();
                          final String violationType =
                              (item['violation_type'] ?? '').toString();
                          final String? signName = item['sign_name']
                              ?.toString();
                          final String timestamp = widget.formatDate(
                            (item['timestamp'] ?? '').toString(),
                          );
                          final int penalty =
                              (item['demerit_penalty'] as num?)?.toInt() ?? 10;
                          return Container(
                            margin: const EdgeInsets.only(top: 6),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.warning_amber_rounded,
                                      size: 16,
                                      color: Colors.redAccent,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Violation: $ruleTitle',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '-$penalty pts',
                                      style: const TextStyle(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Padding(
                                  padding: const EdgeInsets.only(left: 22),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Context: ${(signName != null && signName.isNotEmpty) ? signName : violationType}',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  );
                }),
              ],
            ),
          );
        }
        final uniqueLegacy = widget.legacyViolations.toSet().toList();
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(color: Colors.white12),
              Text(
                uniqueLegacy.isEmpty
                    ? 'Clean drive! Zero traffic violations recorded.'
                    : 'Recorded Violations (${uniqueLegacy.length}):',
                style: TextStyle(
                  color: uniqueLegacy.isEmpty
                      ? Colors.greenAccent
                      : Colors.orangeAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              if (uniqueLegacy.isNotEmpty) ...[
                const SizedBox(height: 6),
                ...uniqueLegacy.map(
                  (v) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            v,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
