import 'package:flutter/material.dart';

import '../core/api_client.dart';

typedef DashboardDestination = ({String label, IconData icon});
typedef DashboardMetric = ({String label, int value, IconData icon});

class Dashboard extends StatelessWidget {
  const Dashboard({
    super.key,
    required this.destinations,
    required this.selected,
    required this.onSelect,
    required this.working,
    required this.child,
    this.storePicker,
    this.unavailable = const {},
  });

  final List<DashboardDestination> destinations;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool working;
  final Widget child;
  final Widget? storePicker;
  final Set<int> unavailable;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final colors = Theme.of(context).colorScheme;
      final navigation = [
        for (final (index, destination) in destinations.indexed)
          Semantics(
            selected: index == selected,
            child: TextButton.icon(
              onPressed: working || unavailable.contains(index)
                  ? null
                  : () => onSelect(index),
              icon: Icon(destination.icon, size: 20),
              label: Text(destination.label),
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                foregroundColor: index == selected
                    ? colors.primary
                    : colors.onSurfaceVariant,
                disabledForegroundColor: unavailable.contains(index)
                    ? colors.onSurface.withValues(alpha: 0.38)
                    : colors.onSurfaceVariant,
                backgroundColor: index == selected
                    ? colors.primaryContainer
                    : Colors.transparent,
                disabledBackgroundColor: index == selected
                    ? colors.primaryContainer
                    : Colors.transparent,
              ),
            ),
          ),
      ];
      final panel = Column(
        children: [
          if (working) const LinearProgressIndicator(),
          Expanded(child: child),
        ],
      );

      if (wide) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 238,
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(right: BorderSide(color: colors.outlineVariant)),
              ),
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  if (storePicker != null) ...[
                    storePicker!,
                    const SizedBox(height: 20),
                  ],
                  for (final button in navigation)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: button,
                    ),
                ],
              ),
            ),
            Expanded(child: panel),
          ],
        );
      }

      return Column(
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(bottom: BorderSide(color: colors.outlineVariant)),
            ),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (storePicker != null) ...[
                  storePicker!,
                  const SizedBox(height: 8),
                ],
                Wrap(spacing: 4, runSpacing: 2, children: navigation),
              ],
            ),
          ),
          Expanded(child: panel),
        ],
      );
    },
  );
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.title,
    required this.description,
    required this.children,
    this.action,
    this.metrics = const [],
  });

  final String title, description;
  final Widget? action;
  final List<DashboardMetric> metrics;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 670;
        final inset = wide ? 32.0 : 16.0;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: ListView(
              key: PageStorageKey(title),
              padding: EdgeInsets.fromLTRB(inset, inset, inset, 32),
              children: [
                Container(
                  padding: EdgeInsets.all(wide ? 28 : 20),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 20,
                    runSpacing: 16,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            description,
                            style: TextStyle(color: colors.onPrimaryContainer),
                          ),
                        ],
                      ),
                      ?action,
                    ],
                  ),
                ),
                if (metrics.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, space) {
                      final columns =
                          space.maxWidth >= 620 && metrics.length == 3
                          ? 3
                          : space.maxWidth >= 320
                          ? 2
                          : 1;
                      final width =
                          (space.maxWidth - (columns - 1) * 12) / columns;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final metric in metrics)
                            SizedBox(
                              width: width,
                              child: DashboardSurface(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      DashboardIcon(metric.icon),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${metric.value}',
                                              style: theme.textTheme.titleLarge
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                            Text(
                                              metric.label,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 20),
                ...children,
              ],
            ),
          ),
        );
      },
    );
  }
}

class DashboardSurface extends StatelessWidget {
  const DashboardSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

List<Widget> dashboardRows({
  required List<Widget> rows,
  required String empty,
  required IconData icon,
}) => [
  if (rows.isEmpty)
    DashboardEmpty(icon: icon, message: empty)
  else
    for (final row in rows)
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: DashboardSurface(child: row),
      ),
];

class DashboardEmpty extends StatelessWidget {
  const DashboardEmpty({super.key, required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => DashboardSurface(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          DashboardIcon(icon),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class DashboardIcon extends StatelessWidget {
  const DashboardIcon(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 20, color: colors.onSecondaryContainer),
    );
  }
}

class DashboardStatus extends StatelessWidget {
  const DashboardStatus(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (fill, ink, icon) = switch (status) {
      'active' || 'approved' || 'delivered' || 'in stock' => (
        const Color(0xffe0f4e9),
        const Color(0xff146140),
        Icons.check_circle_outline,
      ),
      'pending' || 'placed' => (
        const Color(0xffffefd7),
        const Color(0xff784300),
        Icons.schedule,
      ),
      'rejected' || 'banned' || 'out of stock' => (
        const Color(0xfffce8eb),
        const Color(0xff902540),
        Icons.info_outline,
      ),
      _ => (
        const Color(0xffede7fb),
        const Color(0xff56348c),
        Icons.circle_outlined,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: ink),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                statusLabel(status),
                style: TextStyle(
                  color: ink,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
