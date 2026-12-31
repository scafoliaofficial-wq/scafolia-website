import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/state_views.dart';
import '../analytics/forecast_repository.dart';
import 'admin_inventory_repository.dart';
import 'restock_settings.dart';
import '../../../core/touch_text_menu.dart';

/// Lead time and safety buffer for one saved item (ANA-07). They feed the
/// "Reorder" column of the stock forecast.
class RestockSettingsEditor extends ConsumerWidget {
  const RestockSettingsEditor({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(adminRestockSettingsProvider(itemId));
    return settings.when(
      loading: () => const SizedBox(height: 100, child: LoadingView()),
      error: (_, _) => SizedBox(
        height: 240,
        child: ErrorView(
          message: 'Could not load restock settings.',
          onRetry: () => ref.invalidate(adminRestockSettingsProvider(itemId)),
        ),
      ),
      data: (s) => _Form(
        // A new key when the saved values change rebuilds the fields from them.
        key: ValueKey((s.leadTimeDays, s.safetyBuffer, s.isCustom)),
        itemId: itemId,
        initial: s,
      ),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({super.key, required this.itemId, required this.initial});

  final String itemId;
  final RestockSettings initial;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _lead = TextEditingController(
    text: '${widget.initial.leadTimeDays}',
  );
  late final TextEditingController _buffer = TextEditingController(
    text: '${widget.initial.safetyBuffer}',
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _lead.dispose();
    _buffer.dispose();
    super.dispose();
  }

  AdminInventoryRepository get _repo =>
      ref.read(adminInventoryRepositoryProvider);

  Future<void> _run(Future<void> Function() action, String doneMessage) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(forecastProvider);
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(doneMessage)));
      }
      ref.invalidate(adminRestockSettingsProvider(widget.itemId));
    } on ItemSaveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await _run(
      () => _repo.saveRestockSettings(
        widget.itemId,
        leadTimeDays: int.parse(_lead.text.trim()),
        safetyBuffer: int.parse(_buffer.text.trim()),
      ),
      'Restock settings saved.',
    );
  }

  Future<void> _reset() => _run(
    () => _repo.resetRestockSettings(widget.itemId),
    'Back to the default settings.',
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Restocking', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            widget.initial.isCustom
                ? 'Custom settings for this item. They set the "Reorder" amount in the stock forecast.'
                : 'Using the defaults ($defaultLeadTimeDays days, $defaultSafetyBuffer spare units). '
                      'Change them if this item takes longer or shorter to arrive.',
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('lead-time'),
                  controller: _lead,
                  decoration: const InputDecoration(
                    labelText: 'Lead time (days)',
                    helperText: 'From ordering to arriving',
                    helperMaxLines: 2,
                  ),
                  keyboardType: TextInputType.number,
                  validator: validateLeadTime,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  contextMenuBuilder: touchTextMenu,
                  key: const Key('safety-buffer'),
                  controller: _buffer,
                  decoration: const InputDecoration(
                    labelText: 'Safety buffer (units)',
                    helperText: 'Spare stock to keep',
                    helperMaxLines: 2,
                  ),
                  keyboardType: TextInputType.number,
                  validator: validateSafetyBuffer,
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (widget.initial.isCustom)
                TextButton(
                  key: const Key('reset-restock'),
                  onPressed: _busy ? null : _reset,
                  child: const Text('Use defaults'),
                ),
              const SizedBox(width: 8),
              FilledButton(
                key: const Key('save-restock'),
                onPressed: _busy ? null : _save,
                child: const Text('Save settings'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
