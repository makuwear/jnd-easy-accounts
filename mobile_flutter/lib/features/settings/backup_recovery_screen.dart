import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/safe_cast.dart';

class BackupRecoveryScreen extends StatefulWidget {
  const BackupRecoveryScreen({super.key});

  @override
  State<BackupRecoveryScreen> createState() => _BackupRecoveryScreenState();
}

class _BackupRecoveryScreenState extends State<BackupRecoveryScreen> {
  List<dynamic> cloudBackups = [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  Future<void> _loadBackups() async {
    try {
      final res = await context.read<AppState>().api.get('/company/backups');
      if (mounted) {
        setState(() => cloudBackups = List<dynamic>.from(res['backups'] ?? []));
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: LegacyAppBar(
        title: (app.activeCompany?['name'] ?? '').toString(),
        subtitle: 'Cloud Sync, Backup & Recovery',
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: AppTheme.whiteSmoke,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sync Status: ${app.syncStatusText}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
                  const SizedBox(height: 4),
                  Text('Auto-Sync Interval: Every 10 seconds'),
                  Text('Pending Offline Queue: ${app.pendingSyncCount}'),
                  if (app.lastSyncedAt != null) Text('Last Synced: ${app.lastSyncedAt!.toLocal()}'),
                  if (app.lastLocalBackupPath != null)
                    Text('Local Device Backup: ${app.lastLocalBackupPath}', style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            icon: const Icon(Icons.sync),
            label: const Text('SYNC & BACKUP NOW (CLOUD + LOCAL)'),
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    await app.syncNow(forceSnapshot: true);
                    await _loadBackups();
                    if (mounted) {
                      setState(() => busy = false);
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Synced & backed up to Cloud + Device!')));
                    }
                  },
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            icon: const Icon(Icons.cloud_download),
            label: const Text('RESTORE DATA FROM CLOUD BACKUP'),
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    try {
                      await app.restoreFromCloud();
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Restored latest Cloud Backup!')));
                    } catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restore failed: $e')));
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            icon: const Icon(Icons.folder_open),
            label: const Text('RESTORE FROM LOCAL DEVICE BACKUP FILE'),
            onPressed: busy
                ? null
                : () async {
                    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
                    if (res == null || res.files.single.path == null) return;
                    setState(() => busy = true);
                    try {
                      final synced = await app.restoreFromLocalFile(File(res.files.single.path!));
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(synced
                                ? 'Restored from local file and synced to Cloud!'
                                : 'Restored locally (Cloud offline — check connection).'),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restore failed: $e')));
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.share),
            label: const Text('EXPORT / SHARE LOCAL BACKUP (.JSON)'),
            onPressed: () async {
              final path = app.lastLocalBackupPath;
              if (path != null && await File(path).exists()) {
                await Share.shareXFiles([XFile(path)], text: 'JND Eazy Accounts Backup');
              }
            },
          ),
          const SizedBox(height: 16),
          const Text('HOW TO RECOVER DATA IF PHONE CRASHES / IS LOST:', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryDark)),
          const SizedBox(height: 6),
          const Text(
            '1. Every 10 seconds while online, edits are uploaded to Render + Neon PostgreSQL AND saved as a local JSON backup on your phone.\n'
            '2. On a new phone: install the APK, log in with your email + password, open your company, and all data restores automatically (or tap Restore from Cloud).\n'
            '3. From any browser: open https://jnd-easy-accounts-api.onrender.com/admin/login -> Companies & Data -> Download Full JSON Backup.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 16),
          Text('CLOUD SNAPSHOT HISTORY (${cloudBackups.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
          for (final b in cloudBackups)
            ListTile(
              dense: true,
              leading: const Icon(Icons.backup, color: AppTheme.primaryDark),
              title: Text('Snapshot #${b['id']} (${b['storage_type']})'),
              subtitle: Text('${b['created_at']} • ${(toDouble(b['size_bytes']) / 1024).toStringAsFixed(1)} KB'),
              trailing: TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        try {
                          await app.restoreFromCloud(backupId: toIntOrNull(b['id']));
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restored Snapshot #${b['id']}!')));
                          }
                        } catch (e) {
                          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restore failed: $e')));
                        } finally {
                          if (mounted) setState(() => busy = false);
                        }
                      },
                child: const Text('RESTORE'),
              ),
            ),
        ],
      ),
    );
  }
}
