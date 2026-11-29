import 'package:flutter/material.dart';

import '../../app/dashboard.dart';
import '../../app/widgets.dart';
import '../../core/api_client.dart';
import '../../core/files_native.dart'
    if (dart.library.js_interop) '../../core/files_web.dart'
    as files;
import 'admin_repository.dart';
import 'admin_view_model.dart';

class AdminView extends StatefulWidget {
  const AdminView({super.key, required this.repository});
  final AdminRepository repository;
  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> {
  static const destinations = [
    (label: 'Users', icon: Icons.people_outline),
    (label: 'Store requests', icon: Icons.fact_check_outlined),
    (label: 'Categories', icon: Icons.category_outlined),
  ];
  late final model = AdminViewModel(widget.repository);
  AdminRepository get repo => widget.repository;
  final search = TextEditingController();
  int get tab => model.tab;
  String? get role => model.role;
  bool get working => model.working;

  @override
  void dispose() {
    search.dispose();
    model.dispose();
    super.dispose();
  }

  Future<void> edit(Future<void> Function() action) async {
    await perform(context, () => model.save(action));
  }

  void query() => model.query(search: search.text.trim(), role: role);

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: model, builder: (_, _) => body());

  Widget body() => Dashboard(
    destinations: destinations,
    selected: tab,
    onSelect: model.show,
    working: working,
    child: AsyncPanel(
      future: model.records,
      retry: model.reload,
      builder: (items) => switch (tab) {
        0 => users(items),
        1 => applications(items),
        _ => categories(items),
      },
    ),
  );

  Widget users(List<Json> items) => DashboardPage(
    title: 'User management',
    description: 'Find pet-owner and store accounts and manage access.',
    metrics: [
      (label: 'Results shown', value: items.length, icon: Icons.people_outline),
      (
        label: 'Banned in results',
        value: items.where((item) => item['banned_until'] != null).length,
        icon: Icons.block_outlined,
      ),
    ],
    children: [
      DashboardSurface(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  controller: search,
                  maxLength: 100,
                  onSubmitted: working ? null : (_) => query(),
                  decoration: InputDecoration(
                    labelText: 'Search name or phone',
                    counterText: '',
                    suffixIcon: IconButton(
                      tooltip: 'Search users',
                      onPressed: working ? null : query,
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 194,
                child: DropdownButtonFormField<String>(
                  initialValue: role ?? '',
                  decoration: const InputDecoration(labelText: 'Account type'),
                  onChanged: working
                      ? null
                      : (value) => model.query(
                          search: search.text.trim(),
                          role: value == '' ? null : value,
                        ),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('All users')),
                    DropdownMenuItem(
                      value: 'pet_owner',
                      child: Text('Pet owners'),
                    ),
                    DropdownMenuItem(
                      value: 'store_owner',
                      child: Text('Pet stores'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      ...dashboardRows(
        icon: Icons.people_outline,
        empty: 'No users match your search.',
        rows: [
          for (final item in items)
            ListTile(
              leading: DashboardIcon(
                item['role'] == 'store_owner'
                    ? Icons.storefront_outlined
                    : Icons.person_outline,
              ),
              isThreeLine: true,
              title: Text(item['name'] as String),
              subtitle: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    "${statusLabel(item['role'] as String)} · ${item['phone']}",
                  ),
                  DashboardStatus(
                    item['banned_until'] == null ? 'active' : 'banned',
                  ),
                ],
              ),
              trailing: PopupMenuButton<String>(
                enabled: !working,
                tooltip: 'Ban user',
                onSelected: (value) async {
                  final approved = await confirm(
                    context,
                    'Ban ${item['name']} for one $value?',
                    'Confirm ban',
                  );
                  if (approved && mounted) {
                    await edit(() => repo.ban(item['id'] as int, value));
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'day', child: Text('Ban for 1 day')),
                  PopupMenuItem(value: 'week', child: Text('Ban for 1 week')),
                  PopupMenuItem(value: 'month', child: Text('Ban for 1 month')),
                ],
              ),
            ),
        ],
      ),
    ],
  );

  Widget applications(List<Json> items) => DashboardPage(
    title: 'Store requests',
    description:
        'Review submitted licenses and decide which stores can sell on MITT.',
    metrics: [
      (
        label: 'Pending review',
        value: items.where((item) => item['status'] == 'pending').length,
        icon: Icons.schedule,
      ),
      (
        label: 'Approved',
        value: items.where((item) => item['status'] == 'approved').length,
        icon: Icons.verified_outlined,
      ),
      (
        label: 'Rejected',
        value: items.where((item) => item['status'] == 'rejected').length,
        icon: Icons.block_outlined,
      ),
    ],
    children: [
      ...dashboardRows(
        icon: Icons.fact_check_outlined,
        empty: 'No applications yet.',
        rows: [
          for (final item in items)
            ListTile(
              leading: const DashboardIcon(Icons.storefront_outlined),
              title: Text(item['name'] as String),
              subtitle: Align(
                alignment: Alignment.centerLeft,
                child: DashboardStatus(item['status'] as String),
              ),
              trailing: TextButton(
                onPressed: working ? null : () => review(item),
                child: const Text('View license'),
              ),
            ),
        ],
      ),
    ],
  );

  Future<void> review(Json item) async {
    final uri = repo.api.url("/files/${item['license_id']}");
    final filename = item['filename'] as String;
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        icon: const Icon(Icons.assignment_outlined),
        title: Text(item['name'] as String),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DashboardStatus(item['status'] as String),
              const SizedBox(height: 12),
              Text(filename),
              if (RegExp(
                r'\.(jpe?g|png)$',
                caseSensitive: false,
              ).hasMatch(filename))
                Image.network(
                  uri.toString(),
                  height: 200,
                  errorBuilder: (_, _, _) =>
                      const Text('License preview unavailable'),
                ),
              TextButton.icon(
                onPressed: () => files.openUrl(uri),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open license'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Close'),
          ),
          if (item['status'] == 'pending') ...[
            OutlinedButton(
              onPressed: () => Navigator.pop(dialog, 'rejected'),
              child: const Text('Reject'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, 'approved'),
              child: const Text('Approve'),
            ),
          ],
        ],
      ),
    );
    if (result != null && mounted) {
      await edit(() => repo.review(item['id'] as int, result));
    }
  }

  Widget categories(List<Json> items) => DashboardPage(
    title: 'Platform categories',
    description: 'Organize products so shoppers can find what they need.',
    action: FilledButton.icon(
      onPressed: working ? null : () => categoryForm(),
      icon: const Icon(Icons.add),
      label: const Text('Add category'),
    ),
    metrics: [
      (label: 'Categories', value: items.length, icon: Icons.category_outlined),
    ],
    children: [
      ...dashboardRows(
        icon: Icons.category_outlined,
        empty: 'No categories yet.',
        rows: [
          for (final item in items)
            ListTile(
              leading: const DashboardIcon(Icons.label_outline),
              title: Text(item['name'] as String),
              trailing: PopupMenuButton<String>(
                enabled: !working,
                tooltip: 'Manage category',
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
                onSelected: (value) async {
                  if (value == 'edit') {
                    await categoryForm(item);
                  } else if (await confirm(
                        context,
                        'Delete ${item['name']}?',
                        'Delete',
                      ) &&
                      mounted) {
                    await edit(() => repo.deleteCategory(item['id'] as int));
                  }
                },
              ),
            ),
        ],
      ),
    ],
  );

  Future<void> categoryForm([Json? item]) async {
    final name = await prompt(
      context,
      item == null ? 'Add category' : 'Edit category',
      'Category name',
      initial: item?['name'] as String? ?? '',
      validate: (value) =>
          value.length > 80 ? 'Use up to 80 characters.' : null,
    );
    if (name != null && mounted) {
      await edit(() => repo.saveCategory(item?['id'] as int?, name));
    }
  }
}
