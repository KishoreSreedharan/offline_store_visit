import 'package:flutter/material.dart';

import '../../models/sync_status.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({
    super.key,
    required this.status,
    required this.syncing,
  });
  final SyncStatus status;
  final bool syncing;

  @override
  Widget build(BuildContext context) {
    final (label, icon, ink, fill) = syncing
        ? (
            'Syncing',
            Icons.sync_rounded,
            const Color(0xff21549a),
            const Color(0xffe9f2ff),
          )
        : switch (status) {
            SyncStatus.pending => (
              'Pending',
              Icons.schedule_rounded,
              const Color(0xff834b06),
              const Color(0xfffff3d9),
            ),
            SyncStatus.failed => (
              'Sync failed',
              Icons.cloud_off_outlined,
              const Color(0xffa53326),
              const Color(0xffffefea),
            ),
            SyncStatus.synced => (
              'Synced',
              Icons.cloud_done_outlined,
              const Color(0xff006047),
              const Color(0xffdef6ed),
            ),
          };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: ink),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
