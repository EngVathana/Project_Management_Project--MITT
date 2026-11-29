import 'package:flutter/material.dart';

import '../../app/dashboard.dart';
import '../../app/widgets.dart';
import '../../core/api_client.dart';
import '../../core/files_native.dart'
    if (dart.library.js_interop) '../../core/files_web.dart'
    as files;
import '../../core/picked_file.dart';
import 'seller_repository.dart';
import 'seller_view_model.dart';

class SellerView extends StatefulWidget {
  const SellerView({super.key, required this.repository});
  final SellerRepository repository;
  @override
  State<SellerView> createState() => _SellerViewState();
}

class _SellerViewState extends State<SellerView> {
  static const destinations = [
    (label: 'Products', icon: Icons.inventory_2_outlined),
    (label: 'Stock', icon: Icons.warehouse_outlined),
    (label: 'Deliveries', icon: Icons.local_shipping_outlined),
    (label: 'Registration', icon: Icons.storefront_outlined),
  ];
  late final model = SellerViewModel(widget.repository);
  SellerRepository get repo => widget.repository;
  int? get store => model.store;
  int get tab => model.tab;
  bool get working => model.working;

  @override
  void dispose() {
    model.dispose();
    super.dispose();
  }

  Future<void> change(
    Future<void> Function() action, {
    bool reloadStores = false,
  }) async {
    await perform(
      context,
      () => model.save(action, reloadStores: reloadStores),
    );
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: model, builder: (_, _) => body());

  Widget body() => AsyncPanel(
    future: model.stores,
    retry: model.refreshStores,
    builder: (owned) {
      final approved = owned.where((item) => item['status'] == 'approved');
      return Dashboard(
        destinations: destinations,
        selected: store == null ? 3 : tab,
        unavailable: store == null ? const {0, 1, 2} : const {},
        onSelect: model.show,
        working: working,
        storePicker: Row(
          children: [
            if (approved.isNotEmpty)
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: ValueKey(store),
                  initialValue: store,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Active store'),
                  onChanged: working ? null : model.selectStore,
                  items: [
                    for (final item in approved)
                      DropdownMenuItem(
                        value: item['id'] as int,
                        child: Text(
                          item['name'] as String,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
            IconButton(
              tooltip: 'Refresh stores',
              onPressed: working ? null : model.refreshStores,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        child: tab == 3 || store == null
            ? registration(owned)
            : AsyncPanel(
                future: model.records!,
                retry: model.refreshRecords,
                builder: (items) => switch (tab) {
                  0 => products(items),
                  1 => stock(items),
                  _ => deliveries(items),
                },
              ),
      );
    },
  );

  Widget registration(List<Json> owned) => DashboardPage(
    title: 'Store registration',
    description: 'Submit a business license and track approval for each store.',
    action: FilledButton.icon(
      onPressed: working ? null : register,
      icon: const Icon(Icons.add_business_outlined),
      label: const Text('Register a store'),
    ),
    metrics: [
      (
        label: 'Approved stores',
        value: owned.where((item) => item['status'] == 'approved').length,
        icon: Icons.verified_outlined,
      ),
      (
        label: 'Pending review',
        value: owned.where((item) => item['status'] == 'pending').length,
        icon: Icons.schedule,
      ),
    ],
    children: [
      ...dashboardRows(
        icon: Icons.storefront_outlined,
        empty: 'Register your first store to start selling on MITT.',
        rows: [
          for (final item in owned)
            ListTile(
              leading: const DashboardIcon(Icons.storefront_outlined),
              title: Text(item['name'] as String),
              trailing: DashboardStatus(item['status'] as String),
            ),
        ],
      ),
    ],
  );

  Future<void> register() async {
    final name = await prompt(
      context,
      'Register a store',
      'Store name',
      validate: (value) =>
          value.length > 100 ? 'Use up to 100 characters.' : null,
    );
    if (name == null || !mounted) return;
    final license = await files.pick(
      context,
      'image/png,image/jpeg,application/pdf',
    );
    if (license == null || !mounted) return;
    await change(() async {
      final id = await repo.api.upload('license', license.name, license.bytes);
      await repo.registerStore(name, id);
      if (mounted) notify(context, 'License submitted for review.');
    }, reloadStores: true);
  }

  Widget products(List<Json> items) => DashboardPage(
    title: 'Product catalog',
    description: 'Manage listings, prices, and photos for your active store.',
    action: FilledButton.icon(
      onPressed: working ? null : () => edit(),
      icon: const Icon(Icons.add),
      label: const Text('Add product'),
    ),
    metrics: [
      (
        label: 'Products listed',
        value: items.length,
        icon: Icons.inventory_2_outlined,
      ),
    ],
    children: [
      ...dashboardRows(
        icon: Icons.inventory_2_outlined,
        empty: 'No products yet. Add your first product to start your catalog.',
        rows: [
          for (final item in items)
            ListTile(
              leading: ProductPhoto(
                api: repo.api,
                id: item['photo_id'] as int?,
              ),
              title: Text(item['name'] as String),
              isThreeLine: true,
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    money(item['price_minor'] as int),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    item['description'] as String,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              trailing: PopupMenuButton<String>(
                enabled: !working,
                tooltip: 'Manage product',
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
                onSelected: (value) async {
                  if (value == 'edit') {
                    await edit(item);
                  } else if (await confirm(
                        context,
                        'Delete ${item['name']}?',
                        'Delete',
                      ) &&
                      mounted) {
                    await change(() => repo.archive(store!, item['id'] as int));
                  }
                },
              ),
            ),
        ],
      ),
    ],
  );

  Future<void> edit([Json? item]) async {
    final storeId = store!;
    final List<Json> categories;
    try {
      categories = await repo.categories();
    } on ApiFailure catch (error) {
      if (mounted) notify(context, error.message);
      return;
    }
    if (!mounted) return;
    final input = await showDialog<({Json fields, PickedFile? photo})>(
      context: context,
      builder: (_) => _ProductForm(item: item, categories: categories),
    );
    if (input == null || !mounted) return;
    await change(() async {
      final photo = input.photo;
      if (photo != null) {
        input.fields['photo_id'] = await repo.api.upload(
          'product',
          photo.name,
          photo.bytes,
        );
      }
      await repo.saveProduct(storeId, item?['id'] as int?, input.fields);
    });
  }

  Widget stock(List<Json> items) => DashboardPage(
    title: 'Stock management',
    description:
        'Check availability and update quantities for your active store.',
    metrics: [
      (
        label: 'Units in stock',
        value: items.fold<int>(
          0,
          (total, item) => total + (item['stock'] as int),
        ),
        icon: Icons.warehouse_outlined,
      ),
      (
        label: 'Out of stock',
        value: items.where((item) => item['stock'] == 0).length,
        icon: Icons.warning_amber_outlined,
      ),
    ],
    children: [
      ...dashboardRows(
        icon: Icons.warehouse_outlined,
        empty: 'Add a product to start managing stock.',
        rows: [
          for (final item in items)
            ListTile(
              leading: ProductPhoto(
                api: repo.api,
                id: item['photo_id'] as int?,
              ),
              title: Text(item['name'] as String),
              subtitle: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('${item['stock']} units'),
                  DashboardStatus(
                    item['stock'] == 0 ? 'out of stock' : 'in stock',
                  ),
                ],
              ),
              trailing: PopupMenuButton<String>(
                enabled: !working,
                tooltip: 'Manage stock',
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'add', child: Text('Add stock')),
                  PopupMenuItem(value: 'set', child: Text('Edit stock')),
                  PopupMenuItem(value: 'clear', child: Text('Clear stock')),
                ],
                onSelected: (action) async {
                  final storeId = store!;
                  final int amount;
                  if (action == 'clear') {
                    if (!await confirm(
                      context,
                      'Clear stock for ${item['name']}?',
                      'Clear stock',
                    )) {
                      return;
                    }
                    amount = 0;
                  } else {
                    final adding = action == 'add';
                    final units = await prompt(
                      context,
                      adding ? 'Add stock' : 'Edit stock',
                      adding ? 'Units to add' : 'Units in stock',
                      initial: adding ? '' : '${item['stock']}',
                      validate: (value) {
                        final quantity = int.tryParse(value) ?? -1;
                        return quantity < (adding ? 1 : 0) ||
                                quantity > 1000000000
                            ? 'Enter a valid whole number.'
                            : null;
                      },
                    );
                    if (units == null) return;
                    amount = int.parse(units);
                  }
                  if (mounted) {
                    await change(
                      () => repo.stock(
                        storeId,
                        item['id'] as int,
                        action == 'add' ? 'add' : 'set',
                        amount,
                      ),
                    );
                  }
                },
              ),
            ),
        ],
      ),
    ],
  );

  Widget deliveries(List<Json> items) => DashboardPage(
    title: 'Deliveries',
    description: 'Confirm incoming orders and mark them out for delivery.',
    metrics: [
      (
        label: 'Awaiting confirmation',
        value: items.where((item) => item['status'] == 'placed').length,
        icon: Icons.receipt_long_outlined,
      ),
      (
        label: 'Ready to dispatch',
        value: items.where((item) => item['status'] == 'confirmed').length,
        icon: Icons.inventory_2_outlined,
      ),
      (
        label: 'On delivery',
        value: items.where((item) => item['status'] == 'on_delivery').length,
        icon: Icons.local_shipping_outlined,
      ),
    ],
    children: [
      if (items.isEmpty)
        const DashboardEmpty(
          message: 'No orders for this store yet.',
          icon: Icons.local_shipping_outlined,
        ),
      for (final order in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OrderTile(
            order,
            seller: true,
            working: working,
            act: (action) =>
                change(() => repo.transition(order['id'] as int, action)),
          ),
        ),
    ],
  );
}

class _ProductForm extends StatefulWidget {
  const _ProductForm({required this.item, required this.categories});
  final Json? item;
  final List<Json> categories;
  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final form = GlobalKey<FormState>();
  late String name = widget.item?['name'] as String? ?? '';
  late String description = widget.item?['description'] as String? ?? '';
  late String price = widget.item == null
      ? ''
      : ((widget.item!['price_minor'] as int) / 100).toStringAsFixed(2);
  late int category =
      widget.categories.any((item) => item['id'] == widget.item?['category_id'])
      ? widget.item!['category_id'] as int
      : 0;
  PickedFile? photo;

  String? requiredText(String? value, int limit) =>
      value == null || value.trim().isEmpty || value.trim().length > limit
      ? 'Enter between 1 and $limit characters.'
      : null;

  int? parsePrice(String? value) {
    final normalized = value?.trim() ?? '';
    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    final amount =
        100 * int.parse(parts[0]) +
        (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
    return amount > 0 && amount <= 1000000000 ? amount : null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: const Icon(Icons.inventory_2_outlined),
    title: Text(widget.item == null ? 'Add product' : 'Edit product'),
    content: SizedBox(
      width: 380,
      child: Form(
        key: form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InputField(
                label: 'Name',
                initial: name,
                onChanged: (value) => name = value.trim(),
                validator: (value) => requiredText(value, 100),
              ),
              InputField(
                label: 'Description',
                initial: description,
                onChanged: (value) => description = value.trim(),
                validator: (value) => requiredText(value, 2000),
                maxLines: 3,
              ),
              InputField(
                label: 'Price (\$)',
                initial: price,
                onChanged: (value) => price = value.trim(),
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) => parsePrice(value) == null
                    ? 'Enter a positive price with up to two decimals.'
                    : null,
              ),
              DropdownButtonFormField<int>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  const DropdownMenuItem(
                    value: 0,
                    child: Text('Uncategorized'),
                  ),
                  for (final item in widget.categories)
                    DropdownMenuItem(
                      value: item['id'] as int,
                      child: Text(item['name'] as String),
                    ),
                ],
                onChanged: (value) => category = value!,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.image_outlined),
                label: Text(
                  photo?.name ?? 'Choose product photo',
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: () async {
                  final file = await files.pick(
                    context,
                    'image/png,image/jpeg',
                  );
                  if (file != null && mounted) setState(() => photo = file);
                },
              ),
              if (photo != null)
                Image.memory(
                  photo!.bytes,
                  height: 72,
                  errorBuilder: (_, _, _) =>
                      const Text('Image preview unavailable'),
                ),
              if (widget.item == null)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Starting stock: 0 units. Add inventory in Stock after saving.',
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!form.currentState!.validate()) return;
          Navigator.pop(context, (
            fields: <String, dynamic>{
              'name': name,
              'description': description,
              'price_minor': parsePrice(price),
              'category_id': category == 0 ? null : category,
              'photo_id': widget.item?['photo_id'],
            },
            photo: photo,
          ));
        },
        child: const Text('Save product'),
      ),
    ],
  );
}
