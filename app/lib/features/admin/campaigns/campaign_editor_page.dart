import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/media/file_picker.dart';
import '../../../core/media/media_repository.dart';
import '../../../core/media/media_url.dart';
import '../../../core/touch_text_menu.dart';
import '../../../shared/admin_image_picker.dart';
import '../../../shared/admin_photo.dart';
import '../../../shared/app_network_image.dart';
import '../../../shared/state_views.dart';
import '../../campaigns/campaign.dart';
import '../../campaigns/campaign_providers.dart';
import '../../leads/inquiry_models.dart';
import '../../theme/build_theme.dart';
import '../cms/admin_cms_repository.dart';
import 'campaign_draft.dart';
import 'campaigns_admin_page.dart' show campaignStatusLabel;

/// `/admin/campaigns/new` and `/admin/campaigns/<id>`.
class CampaignEditorPage extends ConsumerWidget {
  const CampaignEditorPage({super.key, this.id, this.picker});

  /// Null for a new campaign.
  final String? id;

  /// Replaceable in tests; defaults to the browser file dialog.
  final ImagePickerFn? picker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Material(
      type: MaterialType.transparency,
      child: ref
          .watch(adminCampaignsProvider)
          .when(
            skipLoadingOnReload: true,
            loading: () => const LoadingView(),
            error: (_, _) => ErrorView(
              message: 'Could not load the campaign.',
              onRetry: () => ref.invalidate(adminCampaignsProvider),
            ),
            data: (all) {
              final existing = all.where((c) => c.id == id).firstOrNull;
              if (id != null && existing == null) {
                return EmptyView(
                  message: 'This campaign no longer exists.',
                  action: FilledButton(
                    onPressed: () => context.go('/admin/campaigns'),
                    child: const Text('Back to campaigns'),
                  ),
                );
              }
              return _Editor(
                key: ValueKey(id),
                all: all,
                existing: existing,
                picker: picker,
              );
            },
          ),
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({super.key, required this.all, this.existing, this.picker});
  final List<Campaign> all;
  final Campaign? existing;
  final ImagePickerFn? picker;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _formKey = GlobalKey<FormState>();
  late final Campaign? _old = widget.existing;
  late final DateTime _today = indiaDay(ref.read(campaignClockProvider)());

  late final _name = TextEditingController(text: _old?.name);
  late final _title = TextEditingController(text: _old?.title);
  late final _body = TextEditingController(text: _old?.body);
  late final _offer = TextEditingController(text: _old?.offerLine);
  late final _tag = TextEditingController(text: _old?.tagLabel);
  late final _button = TextEditingController(
    text: _old?.button ?? 'Claim the offer',
  );
  late final _points = TextEditingController(
    text: formatPoints(_old?.points ?? const []),
  );
  late final _options = TextEditingController(
    text: formatOptions(_old?.options ?? const []),
  );

  late CampaignDesign _design = _old?.design ?? CampaignDesign.offer;
  late ServiceCategory _service =
      _old?.service ?? ServiceCategory.customAquascapeBuild;
  late String _image = _old?.imagePath ?? campaignPhotos.first;
  late DateTime _starts = _old?.startsOn ?? _today;
  late DateTime _ends = _old?.endsOn ?? _today.add(const Duration(days: 30));
  late DateTime? _visitsFrom = _old?.visitsFrom;
  late DateTime? _visitsTo = _old?.visitsTo;
  late final Set<DateTime> _full = {...?_old?.fullDays};
  late bool _published = _old?.isPublished ?? false;
  late bool _showTag = _old?.showTag ?? true;
  late bool _showHero = _old?.showHero ?? false;
  late bool _showStrip = _old?.showStrip ?? false;
  late bool _showBand = _old?.showBand ?? false;
  late bool _showPopup = _old?.showPopup ?? false;

  Uint8List? _uploading;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _name,
      _title,
      _body,
      _offer,
      _tag,
      _button,
      _points,
      _options,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Campaign get _draft => Campaign(
    id: _old?.id ?? '',
    slug: _old?.slug ?? campaignSlug(_name.text, widget.all.map((c) => c.slug)),
    design: _design,
    name: _name.text.trim(),
    title: _title.text.trim(),
    body: _body.text.trim(),
    offerLine: _offer.text.trim(),
    tagLabel: _tag.text.trim(),
    button: _button.text.trim(),
    imagePath: _image,
    service: _service,
    startsOn: _starts,
    endsOn: _ends,
    isPublished: _published,
    showTag: _showTag,
    showHero: _showHero,
    showStrip: _showStrip,
    showBand: _showBand,
    showPopup: _showPopup,
    points: parsePoints(_points.text),
    options: parseOptions(_options.text),
    visitsFrom: _visitsFrom,
    visitsTo: _visitsTo,
    fullDays: _full,
  );

  Future<void> _save() async {
    if (_saving) return;
    final fieldsOk = _formKey.currentState!.validate();
    final draft = _draft;
    final problem = !fieldsOk
        ? 'Please check the fields marked in red.'
        : validateCampaignDates(draft);
    setState(() => _error = problem);
    if (problem != null) return;

    setState(() => _saving = true);
    final repo = ref.read(adminCmsRepositoryProvider);
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (_old == null) {
        final last = widget.all.fold(
          -1,
          (m, c) => c.sortOrder > m ? c.sortOrder : m,
        );
        await repo.addCampaign(draft, sortOrder: last + 1);
      } else {
        await repo.updateCampaign(_old.id, draft);
      }
      if (!mounted) return;
      ref.invalidate(adminCampaignsProvider);
      refreshPublicCampaigns(ref);
      final status = draft.statusAt(ref.read(campaignClockProvider)());
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (status) {
            CampaignStatus.live => 'Saved. It is live now.',
            CampaignStatus.scheduled =>
              'Saved. It goes live on '
                  '${DateFormat('d MMMM').format(draft.startsOn)}.',
            CampaignStatus.ended => 'Saved. Its last day has passed.',
            CampaignStatus.draft => 'Saved as a draft. Visitors cannot see it.',
          }),
        ),
      );
      router.go('/admin/campaigns');
    } on CmsAdminException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    String key,
    String label,
    TextEditingController c,
    int max, {
    bool required = false,
    int lines = 1,
    String? help,
    String? Function(String?)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: Key('campaign-$key'),
      contextMenuBuilder: touchTextMenu,
      controller: c,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 6,
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        helperMaxLines: 4,
        alignLabelWithHint: true,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) => setState(() {}), // the preview follows
      validator: (v) {
        final text = (v ?? '').trim();
        if (required && text.isEmpty) return 'Please fill this in';
        if (text.length > max) return 'Use at most $max characters';
        return check?.call(v);
      },
    ),
  );

  Widget _date(
    String key,
    String label,
    DateTime? value,
    ValueChanged<DateTime> set,
  ) => OutlinedButton.icon(
    key: Key('campaign-$key'),
    icon: const Icon(Icons.event_outlined),
    label: Text(
      '$label: ${value == null ? 'choose' : DateFormat('d MMM y').format(value)}',
    ),
    onPressed: () async {
      // The picker works with local dates, campaigns with UTC ones.
      DateTime local(DateTime d) => DateTime(d.year, d.month, d.day);
      final first = local(_today.subtract(const Duration(days: 366)));
      final last = local(_today.add(const Duration(days: 731)));
      var start = local(value ?? _today);
      if (start.isBefore(first)) start = first;
      if (start.isAfter(last)) start = last;
      final d = await showDatePicker(
        context: context,
        initialDate: start,
        firstDate: first,
        lastDate: last,
      );
      if (d == null || !mounted) return;
      setState(() {
        _error = null;
        set(DateTime.utc(d.year, d.month, d.day));
      });
    },
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 10),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _place(String key, String label, bool value, ValueChanged<bool> set) =>
      CheckboxListTile(
        key: Key('campaign-$key'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(label),
        value: value,
        onChanged: (v) => setState(() => set(v ?? false)),
      );

  Widget _photos() {
    final scheme = Theme.of(context).colorScheme;
    final mediaUrl = ref.watch(mediaUrlProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminPhoto(
          path: _image,
          uploading: _uploading,
          height: 200,
          label: 'Campaign photo',
        ),
        const SizedBox(height: 8),
        AdminImagePicker(
          bucket: MediaBucket.publicMedia,
          folder: 'campaigns',
          label: 'Upload a photo',
          uploadedNote: 'Uploaded. Press Save to keep it.',
          picker: widget.picker,
          onPreview: (b) => setState(() => _uploading = b),
          onUploaded: (up) => setState(() => _image = up.path),
        ),
        const SizedBox(height: 12),
        const Text('Or use one of these:'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (i, p) in campaignPhotos.indexed)
              Semantics(
                button: true,
                selected: p == _image,
                label: 'Photo ${i + 1}',
                excludeSemantics: true,
                child: InkWell(
                  key: Key('campaign-photo-$i'),
                  onTap: () => setState(() => _image = p),
                  child: Container(
                    width: 84,
                    height: 60,
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: p == _image
                          ? Border.all(color: scheme.primary, width: 3)
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: AppNetworkImage(
                        url: mediaUrl(p.replaceFirst('.webp', '-s.webp')),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _visits() {
    final day = DateFormat('EEE d MMM');
    final days = _draft.visitDays.take(32).toList();
    return [
      _heading('Days for visits'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _date('visits-from', 'First', _visitsFrom, (d) {
            _visitsFrom = d;
            _visitsTo ??= d.add(const Duration(days: 12));
          }),
          _date('visits-to', 'Last', _visitsTo, (d) => _visitsTo = d),
        ],
      ),
      if (days.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text(
          'Tap a day when it is full, so nobody else can pick it. Sundays are '
          'left out.',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in days)
              FilterChip(
                label: Text(
                  _full.contains(d) ? '${day.format(d)}: full' : day.format(d),
                ),
                selected: _full.contains(d),
                onSelected: (v) =>
                    setState(() => v ? _full.add(d) : _full.remove(d)),
              ),
          ],
        ),
      ],
      const SizedBox(height: 16),
    ];
  }

  Widget _form() {
    final booking = _design == CampaignDesign.booking;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            'name',
            'Campaign name',
            _name,
            60,
            required: true,
            help: _old == null
                ? 'For you, and shown on its leads. It also makes the page '
                      'address.'
                : 'Page address: ${_old.path}',
          ),
          _heading('Page design'),
          SegmentedButton<CampaignDesign>(
            key: const Key('campaign-design'),
            segments: const [
              ButtonSegment(
                value: CampaignDesign.offer,
                icon: Icon(Icons.sell_outlined),
                label: Text('Offer'),
              ),
              ButtonSegment(
                value: CampaignDesign.booking,
                icon: Icon(Icons.event_available_outlined),
                label: Text('Booking'),
              ),
            ],
            selected: {_design},
            onSelectionChanged: (s) => setState(() => _design = s.first),
          ),
          const SizedBox(height: 8),
          Text(
            booking
                ? 'Visitors pick a day and a time on the first screen.'
                : 'A big photo with a countdown, choices with prices, and a '
                      'form.',
          ),
          _heading('Words'),
          _field('title', 'Headline', _title, 80, required: true),
          _field('body', 'Text', _body, 400, lines: 3),
          _field(
            'offer',
            'Offer line',
            _offer,
            100,
            help: 'For example: 15% off custom builds until 31 January',
          ),
          _field(
            'tag-label',
            'Words on the hanging tag',
            _tag,
            16,
            help: 'A few words, like "15% off". Empty: the campaign name.',
          ),
          _field('button', 'Button', _button, 30, required: true),
          _field(
            'points',
            booking ? 'What we do on the visit' : 'What is included',
            _points,
            4000,
            lines: 3,
            help: 'One per line: title | text',
            check: validatePoints,
          ),
          if (!booking)
            _field(
              'options',
              'Choices with prices',
              _options,
              3000,
              lines: 3,
              help:
                  'One per line: name | note | usual price | offer price. '
                  'For example: Desk nano | 30 cm | 12000 | 10200',
              check: validateOptions,
            ),
          _heading('Running dates'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _date('starts', 'First day', _starts, (d) => _starts = d),
              _date('ends', 'Last day', _ends, (d) => _ends = d),
            ],
          ),
          const SizedBox(height: 16),
          if (booking) ..._visits(),
          _heading('Photo'),
          _photos(),
          _heading('Where it shows'),
          _place(
            'show-tag',
            'Hanging tag above WhatsApp, on every page',
            _showTag,
            (v) => _showTag = v,
          ),
          _place(
            'show-hero',
            'Home page: top section',
            _showHero,
            (v) => _showHero = v,
          ),
          _place(
            'show-strip',
            'Home page: strip above the menu',
            _showStrip,
            (v) => _showStrip = v,
          ),
          _place(
            'show-band',
            'Home page: band further down',
            _showBand,
            (v) => _showBand = v,
          ),
          _place(
            'show-popup',
            'Home page: small pop-up, once per visitor',
            _showPopup,
            (v) => _showPopup = v,
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<ServiceCategory>(
            isExpanded: true,
            initialValue: _service,
            decoration: const InputDecoration(
              labelText: 'Service on its leads',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final s in ServiceCategory.values)
                DropdownMenuItem(value: s, child: Text(s.dbValue)),
            ],
            onChanged: (v) => _service = v ?? _service,
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('campaign-published'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Published'),
            subtitle: const Text(
              'Visitors see it from the first day to the last. Off: a draft '
              'only you can see.',
            ),
            value: _published,
            onChanged: (v) => setState(() => _published = v),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                _error!,
                key: const Key('campaign-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('campaign-save'),
            onPressed: _saving || _uploading != null ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final preview = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Live preview', style: t.titleMedium),
        const SizedBox(height: 10),
        CampaignPreview(campaign: _draft, uploading: _uploading),
      ],
    );
    final form = _form();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Back to campaigns',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.go('/admin/campaigns'),
                  ),
                  Expanded(
                    child: Text(
                      _old == null ? 'New campaign' : 'Edit campaign',
                      style: t.headlineSmall,
                    ),
                  ),
                  if (_old != null)
                    Chip(
                      label: Text(
                        campaignStatusLabel(
                          _old.statusAt(ref.watch(campaignClockProvider)()),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, box) => box.maxWidth < 760
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [preview, const SizedBox(height: 24), form],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: form),
                          const SizedBox(width: 32),
                          Expanded(flex: 5, child: preview),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The top of the campaign's page in miniature.
class CampaignPreview extends ConsumerWidget {
  const CampaignPreview({super.key, required this.campaign, this.uploading});
  final Campaign campaign;
  final Uint8List? uploading;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = campaign;
    const white = Colors.white;
    final gold = t.bodyMedium?.copyWith(color: SiteColors.primaryContainer);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        alignment: Alignment.bottomLeft,
        children: [
          Positioned.fill(
            child: uploading != null
                ? Image.memory(uploading!, fit: BoxFit.cover)
                : AppNetworkImage(
                    url: ref.watch(mediaUrlProvider)(c.imagePath),
                    placeholderColor: SiteColors.background,
                  ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x33010206), Color(0xE6010206)],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: 320,
              minWidth: double.infinity,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 96, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.title.isEmpty ? 'Your headline' : c.title,
                    style: t.headlineMedium?.copyWith(color: white),
                  ),
                  if (c.body.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(c.body, style: t.bodyMedium?.copyWith(color: white)),
                  ],
                  if (c.offerLine.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(c.offerLine, style: gold),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DecoratedBox(
                        decoration: const ShapeDecoration(
                          color: SiteColors.primary,
                          shape: StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          child: Text(
                            c.button.isEmpty ? 'Button' : c.button,
                            style: t.labelLarge?.copyWith(
                              color: SiteColors.onPrimary,
                            ),
                          ),
                        ),
                      ),
                      if (c.showTag && c.tagText.isNotEmpty)
                        Text('Tag: ${c.tagText}', style: gold),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
