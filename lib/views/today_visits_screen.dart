import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/visit_controller.dart';
import '../models/sync_status.dart';
import '../routes/app_routes.dart';
import '../utils/date_utils.dart';
import 'widgets/visit_card.dart';

class TodayVisitsScreen extends StatelessWidget {
  const TodayVisitsScreen({super.key});

  Future<void> _logVisit(BuildContext context) async {
    final saved = await Navigator.pushNamed(context, AppRoutes.logVisit);
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Visit saved on this phone.'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<VisitController>();
    final visits = controller.visits;
    final synced = visits.where((v) => v.status == SyncStatus.synced).length;
    final error = controller.loadError ?? controller.syncError;
    return Scaffold(
      appBar: AppBar(
        title: const Text("Today's Visits"),
        actions: [
          IconButton(
            tooltip: 'Retry All',
            onPressed:
                controller.offline || controller.isSyncing || controller.loading
                ? null
                : controller.retryAll,
            icon: const Icon(Icons.sync_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _logVisit(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log Visit'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: controller.loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: controller.refresh,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              children: [
                                _Summary(
                                  date: visitDate(controller.today),
                                  total: visits.length,
                                  synced: synced,
                                ),
                                if (controller.offline)
                                  const ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(Icons.cloud_off_outlined),
                                    title: Text('Offline'),
                                    subtitle: Text(
                                      'Visits are saved here and will sync when you reconnect.',
                                    ),
                                  ),
                                if (error != null)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.error_outline),
                                    title: Text(error),
                                    trailing: TextButton(
                                      onPressed: controller.loadError != null
                                          ? controller.refresh
                                          : controller.retryAll,
                                      child: const Text('Try again'),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        if (visits.isEmpty && controller.loadError == null)
                          const SliverFillRemaining(
                            hasScrollBody: false,
                            child: _EmptyDay(),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                            sliver: SliverList.separated(
                              itemCount: visits.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final visit = visits[index];
                                return VisitCard(
                                  key: ValueKey(visit.id),
                                  visit: visit,
                                  syncing: controller.syncing(visit.id!),
                                  onRetry: controller.offline
                                      ? null
                                      : () => controller.retry(visit.id!),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.date,
    required this.total,
    required this.synced,
  });
  final String date;
  final int total;
  final int synced;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xff103d37), Color(0xff006953)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 17,
                color: Color(0xffabebd4),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  date,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: Color(0x3fffffff), height: 30),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Stat('Visits', total, Colors.white),
              _Stat('Synced', synced, const Color(0xff9df2ca)),
              _Stat('Pending', total - synced, const Color(0xffffd498)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.count, this.color);
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        label: '$count $label',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 29,
                fontWeight: FontWeight.bold,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 104),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircleAvatar(
            radius: 40,
            backgroundColor: Color(0xffdff1e9),
            child: Icon(
              Icons.storefront_outlined,
              size: 40,
              color: Color(0xff006953),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No visits yet',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap Log Visit to record your first stop.\nYou can save visits offline.',
            textAlign: TextAlign.center,
            style: TextStyle(
              height: 1.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
