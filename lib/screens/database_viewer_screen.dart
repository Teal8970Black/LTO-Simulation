import 'package:flutter/material.dart';

import 'database_helper.dart';

class DatabaseViewerScreen extends StatefulWidget {
  const DatabaseViewerScreen({super.key});

  @override
  State<DatabaseViewerScreen> createState() => _DatabaseViewerScreenState();
}

class _DatabaseViewerScreenState extends State<DatabaseViewerScreen> {
  static const List<Map<String, dynamic>> _tables = [
    {
      'name': 'users',
      'columns': [
        'user_id',
        'username',
        'email',
        'password_hash',
        'license_target',
        'demerit_points',
        'created_at',
      ],
    },
    {
      'name': 'scenarios',
      'columns': ['scenario_id', 'name', 'difficulty', 'base_passing_scr'],
    },
    {
      'name': 'lto_rules',
      'columns': [
        'rule_id',
        'code_name',
        'title',
        'description',
        'fine_amount',
        'demerit_penalty',
        'violation_type',
      ],
    },
    {
      'name': 'lto_traffic_signs',
      'columns': [
        'sign_id',
        'sign_code',
        'category',
        'name',
        'asset_path',
        'associated_rule_id',
      ],
    },
    {
      'name': 'user_progress',
      'columns': ['progress_id', 'user_id', 'scenario_id', 'high_score'],
    },
    {
      'name': 'violation_logs',
      'columns': [
        'log_id',
        'user_id',
        'attempt_id',
        'scenario_id',
        'rule_id',
        'sign_id',
        'timestamp',
      ],
    },
  ];

  int _selectedIndex = 0;
  late Future<List<Map<String, dynamic>>> _rowsFuture;

  @override
  void initState() {
    super.initState();
    _loadCurrentTable();
  }

  void _loadCurrentTable() {
    final tableName = _tables[_selectedIndex]['name'] as String;
    setState(() {
      _rowsFuture = DatabaseHelper.instance.getTableRows(tableName);
    });
  }

  @override
  Widget build(BuildContext context) {
    final activeTable = _tables[_selectedIndex];
    final String tableName = activeTable['name'] as String;
    final List<String> expectedColumns = List<String>.from(
      activeTable['columns'] as List,
    );

    return Scaffold(
      backgroundColor: const Color(0xFF0F131E),
      appBar: AppBar(
        title: const Text('SQLite Database Inspector (lto_app.db)'),
        backgroundColor: const Color(0xFF161C2C),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.amber),
            tooltip: 'Refresh Table',
            onPressed: _loadCurrentTable,
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Table Selector Bar (MySQL / phpMyAdmin tabs)
          Container(
            color: const Color(0xFF161C2C),
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(_tables.length, (i) {
                  final tName = _tables[i]['name'] as String;
                  final bool isSelected = i == _selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        Icons.table_chart_rounded,
                        size: 16,
                        color: isSelected ? Colors.black : Colors.amber,
                      ),
                      label: Text(
                        tName,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                          color: isSelected ? Colors.black : Colors.white70,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: Colors.amber,
                      backgroundColor: const Color(0xFF232B3E),
                      onSelected: (_) {
                        setState(() {
                          _selectedIndex = i;
                          _loadCurrentTable();
                        });
                      },
                    ),
                  );
                }),
              ),
            ),
          ),

          // SQL Query Header Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFF1B2234),
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _rowsFuture,
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return Row(
                  children: [
                    const Icon(
                      Icons.terminal_rounded,
                      color: Colors.greenAccent,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'SELECT * FROM $tableName;   ($count row${count == 1 ? '' : 's'})',
                        style: const TextStyle(
                          color: Colors.greenAccent,
                          fontFamily: 'monospace',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // MySQL-style Data Table Grid
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _rowsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.amber),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'SQL Error: ${snapshot.error}',
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  );
                }

                final rows = snapshot.data ?? [];
                final List<String> columns = rows.isNotEmpty
                    ? rows.first.keys.toList()
                    : expectedColumns;

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF181E2C),
                        border: Border.all(color: Colors.white24),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DataTable(
                        headingRowColor: WidgetStateProperty.all(
                          const Color(0xFF252E44),
                        ),
                        dataRowColor: WidgetStateProperty.resolveWith((states) {
                          return const Color(0xFF181E2C);
                        }),
                        border: TableBorder.all(
                          color: Colors.white12,
                          width: 1,
                        ),
                        columnSpacing: 22,
                        headingTextStyle: const TextStyle(
                          color: Colors.amber,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                        ),
                        dataTextStyle: const TextStyle(
                          color: Colors.white,
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                        ),
                        columns: columns
                            .map((col) => DataColumn(label: Text(col)))
                            .toList(),
                        rows: rows.isEmpty
                            ? [
                                DataRow(
                                  cells: List.generate(
                                    columns.length,
                                    (idx) => DataCell(
                                      Text(
                                        idx == 0 ? '(0 rows in table)' : '',
                                        style: const TextStyle(
                                          color: Colors.white38,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ]
                            : rows.map((row) {
                                return DataRow(
                                  cells: columns.map((col) {
                                    final val = row[col];
                                    final bool isNull = val == null;
                                    return DataCell(
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 320,
                                        ),
                                        child: Text(
                                          isNull ? 'NULL' : val.toString(),
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: isNull
                                                ? Colors.white38
                                                : Colors.white,
                                            fontStyle: isNull
                                                ? FontStyle.italic
                                                : FontStyle.normal,
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                );
                              }).toList(),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
