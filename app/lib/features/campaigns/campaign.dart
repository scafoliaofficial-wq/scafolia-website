import 'package:intl/intl.dart';

import '../leads/inquiry_models.dart';

/// How a campaign's page is laid out.
enum CampaignDesign {
  /// Photo, countdown, sizes with prices and a form.
  offer,

  /// A day and time picker on the first screen.
  booking;

  static CampaignDesign fromDb(Object? v) =>
      v == booking.name ? booking : offer;
}

enum CampaignStatus { draft, scheduled, live, ended }

/// A line under "What's included" on a campaign's page.
class CampaignPoint {
  const CampaignPoint(this.title, [this.text = '']);
  final String title;
  final String text;
}

/// Something to choose on an offer page, e.g. a tank size. [offerPrice] is
/// shown with [price] struck through.
class CampaignOption {
  const CampaignOption(
    this.name, {
    this.note = '',
    this.price,
    this.offerPrice,
  });
  final String name;
  final String note;
  final num? price;
  final num? offerPrice;
}

/// Campaign dates are whole days in India, wherever the visitor is.
const _india = Duration(hours: 5, minutes: 30);

/// The calendar day in India at [now], as a UTC midnight like every
/// [Campaign] date, so days compare without time zones getting in the way.
DateTime indiaDay(DateTime now) {
  final t = now.toUtc().add(_india);
  return DateTime.utc(t.year, t.month, t.day);
}

final _dbDate = DateFormat('yyyy-MM-dd');

/// An offer or booking drive with its own page at [path], shown around the
/// site while it is published and running. Edited at `/admin/campaigns`.
class Campaign {
  const Campaign({
    required this.id,
    required this.slug,
    required this.name,
    required this.title,
    required this.button,
    required this.imagePath,
    required this.startsOn,
    required this.endsOn,
    this.design = CampaignDesign.offer,
    this.body = '',
    this.offerLine = '',
    this.tagLabel = '',
    this.service = ServiceCategory.general,
    this.isPublished = false,
    this.showTag = true,
    this.showHero = false,
    this.showStrip = false,
    this.showBand = false,
    this.showPopup = false,
    this.points = const [],
    this.options = const [],
    this.visitsFrom,
    this.visitsTo,
    this.fullDays = const {},
    this.sortOrder = 0,
  });

  factory Campaign.fromRow(Map<String, dynamic> r) {
    String s(String k) => (r[k] as String?) ?? '';
    DateTime? day(Object? v) => v is String ? _dbDate.parseUtc(v) : null;
    List<Map<String, dynamic>> list(String k) => [
      for (final e in (r[k] as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];
    return Campaign(
      id: r['id'] as String,
      slug: s('slug'),
      design: CampaignDesign.fromDb(r['design']),
      name: s('name'),
      title: s('title'),
      body: s('body'),
      offerLine: s('offer_line'),
      tagLabel: s('tag_label'),
      button: s('button'),
      imagePath: s('image_path'),
      service: ServiceCategory.values.firstWhere(
        (c) => c.dbValue == r['service_category'],
        orElse: () => ServiceCategory.general,
      ),
      startsOn: day(r['starts_on'])!,
      endsOn: day(r['ends_on'])!,
      isPublished: r['is_published'] == true,
      showTag: r['show_tag'] == true,
      showHero: r['show_hero'] == true,
      showStrip: r['show_strip'] == true,
      showBand: r['show_band'] == true,
      showPopup: r['show_popup'] == true,
      points: [
        for (final p in list('points'))
          CampaignPoint('${p['title'] ?? ''}', '${p['text'] ?? ''}'),
      ],
      options: [
        for (final o in list('options'))
          CampaignOption(
            '${o['name'] ?? ''}',
            note: '${o['note'] ?? ''}',
            price: o['price'] as num?,
            offerPrice: o['offer_price'] as num?,
          ),
      ],
      visitsFrom: day(r['visits_from']),
      visitsTo: day(r['visits_to']),
      fullDays: {
        for (final d in (r['full_days'] as List?) ?? const []) ?day(d),
      },
      sortOrder: (r['sort_order'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String slug;
  final CampaignDesign design;

  /// What the admin calls it; also shown on its leads.
  final String name;
  final String title;
  final String body;
  final String offerLine;
  final String tagLabel;
  final String button;
  final String imagePath;
  final ServiceCategory service;

  /// First and last day, both included.
  final DateTime startsOn;
  final DateTime endsOn;
  final bool isPublished;
  final bool showTag;
  final bool showHero;
  final bool showStrip;
  final bool showBand;
  final bool showPopup;
  final List<CampaignPoint> points;
  final List<CampaignOption> options;
  final DateTime? visitsFrom;
  final DateTime? visitsTo;
  final Set<DateTime> fullDays;
  final int sortOrder;

  String get path => '/offers/$slug';

  /// The few words on the hanging tag.
  String get tagText => tagLabel.isEmpty ? name : tagLabel;

  /// The moment the last day ends in India.
  DateTime get endsAt => endsOn.add(const Duration(days: 1)).subtract(_india);

  CampaignStatus statusAt(DateTime now) {
    final today = indiaDay(now);
    if (!isPublished) return CampaignStatus.draft;
    if (today.isBefore(startsOn)) return CampaignStatus.scheduled;
    return today.isAfter(endsOn) ? CampaignStatus.ended : CampaignStatus.live;
  }

  bool isLiveAt(DateTime now) => statusAt(now) == CampaignStatus.live;

  /// Every day of the booking period except Sundays, full ones included.
  List<DateTime> get visitDays {
    final from = visitsFrom, to = visitsTo;
    if (from == null || to == null) return const [];
    return [
      for (var d = from; !d.isAfter(to); d = d.add(const Duration(days: 1)))
        if (d.weekday != DateTime.sunday) d,
    ];
  }

  /// Days a visitor can still pick: not full, and after today.
  List<DateTime> openDaysAt(DateTime now) {
    final today = indiaDay(now);
    return [
      for (final d in visitDays)
        if (d.isAfter(today) && !fullDays.contains(d)) d,
    ];
  }

  Map<String, dynamic> toRow() {
    final booking = design == CampaignDesign.booking;
    String? day(DateTime? d) => d == null ? null : _dbDate.format(d);
    return {
      'slug': slug,
      'design': design.name,
      'name': name.trim(),
      'title': title.trim(),
      'body': body.trim(),
      'offer_line': offerLine.trim(),
      'tag_label': tagLabel.trim(),
      'button': button.trim(),
      'image_path': imagePath,
      'service_category': service.dbValue,
      'starts_on': day(startsOn),
      'ends_on': day(endsOn),
      'is_published': isPublished,
      'show_tag': showTag,
      'show_hero': showHero,
      'show_strip': showStrip,
      'show_band': showBand,
      'show_popup': showPopup,
      'points': [
        for (final p in points) {'title': p.title, 'text': p.text},
      ],
      'options': [
        for (final o in options)
          {
            'name': o.name,
            'note': o.note,
            'price': o.price,
            'offer_price': o.offerPrice,
          },
      ],
      'visits_from': booking ? day(visitsFrom) : null,
      'visits_to': booking ? day(visitsTo) : null,
      'full_days': [
        if (booking)
          for (final d in fullDays) day(d),
      ],
    };
  }
}
