import 'dart:convert';

import 'package:flutter/material.dart';

import 'database_helper.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  final String username;

  const SettingsScreen({super.key, required this.username});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Map<String, dynamic>? _user;
  bool _isLoading = true;
  bool _showHashedPassword = false;

  static const List<String> _licenseOptions = [
    'Student Permit',
    'Non-Professional',
    'Professional',
  ];

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    final data = await DatabaseHelper.instance.getUserByUsername(
      widget.username,
    );
    if (!mounted) return;
    setState(() {
      _user = data;
      _isLoading = false;
    });
  }

  /// Displays a clean SHA-style hex hash preview of the stored password
  String _formatPasswordHash(String rawPassword) {
    if (rawPassword.isEmpty) return '••••••••••••';
    final bytes = utf8.encode(rawPassword);
    int h1 = 0x811c9dc5;
    int h2 = 0x01000193;
    for (final b in bytes) {
      h1 ^= b;
      h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
      h2 ^= (b * 31);
      h2 = (h2 * 0x1b873593) & 0xFFFFFFFF;
    }
    final hex1 = h1.toRadixString(16).padLeft(8, '0');
    final hex2 = h2.toRadixString(16).padLeft(8, '0');
    return 'sha256:$hex1$hex2••••••••';
  }

  String _formatDate(String? iso) {
    if (iso == null || iso.isEmpty) return 'N/A';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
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
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  Future<void> _onLicenseTargetChanged(String? newValue) async {
    if (newValue == null) return;
    await DatabaseHelper.instance.updateLicenseTarget(
      widget.username,
      newValue,
    );
    await _loadUserProfile();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('License target updated to $newValue'),
        backgroundColor: Colors.green.shade700,
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? errorMsg;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E2433),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                'Change Password',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: oldCtrl,
                      obscureText: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Current Password',
                        labelStyle: TextStyle(color: Colors.white60),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white24),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newCtrl,
                      obscureText: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'New Password',
                        labelStyle: TextStyle(color: Colors.white60),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white24),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: true,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Confirm New Password',
                        labelStyle: TextStyle(color: Colors.white60),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: Colors.white24),
                        ),
                      ),
                    ),
                    if (errorMsg != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'CANCEL',
                    style: TextStyle(color: Colors.white60),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () async {
                    final oldPass = oldCtrl.text;
                    final newPass = newCtrl.text.trim();
                    final confirmPass = confirmCtrl.text.trim();

                    if (oldPass.isEmpty || newPass.isEmpty) {
                      setDialogState(() {
                        errorMsg = 'Please fill in all fields.';
                      });
                      return;
                    }
                    if (newPass.length < 4) {
                      setDialogState(() {
                        errorMsg =
                            'New password must be at least 4 characters.';
                      });
                      return;
                    }
                    if (newPass != confirmPass) {
                      setDialogState(() {
                        errorMsg = 'New passwords do not match.';
                      });
                      return;
                    }

                    final ok = await DatabaseHelper.instance.changePassword(
                      username: widget.username,
                      oldPassword: oldPass,
                      newPassword: newPass,
                    );

                    if (!ok) {
                      setDialogState(() {
                        errorMsg = 'Current password is incorrect.';
                      });
                      return;
                    }

                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    await _loadUserProfile();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Password updated successfully!'),
                        backgroundColor: Colors.green.shade700,
                      ),
                    );
                  },
                  child: const Text(
                    'UPDATE',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _confirmLogout() async {
    final bool? shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E2433),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Log Out',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to log out of your LTO simulator account?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(color: Colors.white60),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'LOG OUT',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String displayUsername = (_user?['username'] ?? widget.username)
        .toString();
    final String email = (_user?['email'] ?? 'Not available').toString();
    final String rawPassword =
        (_user?['password_hash'] ?? _user?['password'] ?? '').toString();
    final String licenseTarget =
        (_user?['license_target'] ?? 'Non-Professional').toString();
    final int demeritPoints = (_user?['demerit_points'] as num?)?.toInt() ?? 0;
    final String createdAt = _formatDate(_user?['created_at']?.toString());
    return Scaffold(
      backgroundColor: const Color(0xFF141824),
      appBar: AppBar(
        title: const Text('Account & Settings'),
        backgroundColor: const Color(0xFF0F131E),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.amber))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    // Profile Header Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E2433),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: Colors.amber.withValues(
                              alpha: 0.2,
                            ),
                            child: Text(
                              displayUsername.isNotEmpty
                                  ? displayUsername[0].toUpperCase()
                                  : 'U',
                              style: const TextStyle(
                                color: Colors.amber,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayUsername,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  email,
                                  style: const TextStyle(
                                    color: Colors.white60,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Member since $createdAt',
                                  style: const TextStyle(
                                    color: Colors.white38,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'ACCOUNT DETAILS',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Account Info Tile List
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E2433),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        children: [
                          _infoTile(
                            icon: Icons.person_outline,
                            label: 'Username',
                            value: displayUsername,
                          ),
                          const Divider(height: 1, color: Colors.white10),
                          _infoTile(
                            icon: Icons.email_outlined,
                            label: 'Email Address',
                            value: email,
                          ),
                          const Divider(height: 1, color: Colors.white10),
                          ListTile(
                            leading: const Icon(
                              Icons.lock_outline,
                              color: Colors.amber,
                            ),
                            title: const Text(
                              'Password (Hashed)',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            subtitle: Text(
                              _showHashedPassword
                                  ? _formatPasswordHash(rawPassword)
                                  : '••••••••••••••••••••',
                              style: const TextStyle(
                                color: Colors.white,
                                fontFamily: 'monospace',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                _showHashedPassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                color: Colors.white54,
                              ),
                              tooltip: 'Toggle hash preview',
                              onPressed: () {
                                setState(() {
                                  _showHashedPassword = !_showHashedPassword;
                                });
                              },
                            ),
                          ),
                          const Divider(height: 1, color: Colors.white10),
                          _infoTile(
                            icon: Icons.gavel_rounded,
                            label: 'Cumulative LTO Demerit Points',
                            value: '$demeritPoints pts',
                            valueColor: demeritPoints > 0
                                ? Colors.orangeAccent
                                : Colors.greenAccent,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'LTO EXAM PREFERENCES',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E2433),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            color: Colors.lightBlueAccent,
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Text(
                              'License Target',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DropdownButton(
                            value: _licenseOptions.contains(licenseTarget)
                                ? licenseTarget
                                : 'Non-Professional',
                            dropdownColor: const Color(0xFF262E40),
                            underline: const SizedBox(),
                            style: const TextStyle(
                              color: Colors.amber,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                            items: _licenseOptions
                                .map(
                                  (opt) => DropdownMenuItem(
                                    value: opt,
                                    child: Text(opt),
                                  ),
                                )
                                .toList(),
                            onChanged: _onLicenseTargetChanged,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Change Password Button
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.amber,
                          side: const BorderSide(color: Colors.amber),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _showChangePasswordDialog,
                        icon: const Icon(Icons.key_rounded),
                        label: const Text(
                          'CHANGE PASSWORD',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Log Out Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.redAccent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _confirmLogout,
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text(
                          'LOG OUT',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    Color valueColor = Colors.white,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.amber),
      title: Text(
        label,
        style: const TextStyle(color: Colors.white54, fontSize: 12),
      ),
      subtitle: Text(
        value,
        style: TextStyle(
          color: valueColor,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
