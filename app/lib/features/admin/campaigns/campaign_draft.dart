import '../../campaigns/campaign.dart';

/// Photos that ship with the website, offered beside the admin's own uploads.
const campaignPhotos = [
  'brand/gallery/night-garden.webp',
  'brand/gallery/open-water.webp',
  'brand/gallery/planted-classic.webp',
  'brand/gallery/driftwood-arch.webp',
  'brand/gallery/mossy-stumps.webp',
  'brand/gallery/vertical-vivarium.webp',
  'brand/gallery/pink-forest.webp',
  'brand/gallery/framed-greenery.webp',
];

const maxCampaignPoints = 12;
const maxCampaignOptions = 9;
const maxVisitSpan = Duration(days: 31);

/// "New year, new tank!" -> "new-year-new-tank", with a number added when a
/// campaign in [taken] already has that address.
String campaignSlug(String name, Iterable<String> taken) {
  var base = name
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (base.length > 50) {
    base = base.substring(0, 50).replaceAll(RegExp(r'-+$'), '');
  }
  if (base.isEmpty) base = 'offer';
  var slug = base;
  for (var n = 2; taken.contains(slug); n++) {
    slug = '$base-$n';
  }
  return slug;
}

List<List<String>> _lines(String text) => [
  for (final line in text.split('\n'))
    if (line.trim().isNotEmpty)
      [for (final part in line.split('|')) part.trim()],
];

/// One point per line: "Title | text", the text being optional.
List<CampaignPoint> parsePoints(String text) => [
  for (final p in _lines(text)) CampaignPoint(p[0], p.skip(1).join(' | ')),
];

String formatPoints(List<CampaignPoint> points) => points
    .map((p) => p.text.isEmpty ? p.title : '${p.title} | ${p.text}')
    .join('\n');

String? validatePoints(String? text) {
  final all = parsePoints(text ?? '');
  if (all.length > maxCampaignPoints) {
    return 'Use at most $maxCampaignPoints lines';
  }
  for (final p in all) {
    if (p.title.isEmpty) return 'Start each line with a title';
    if (p.title.length > 80 || p.text.length > 200) {
      return 'Too long: "${p.title.length > 30 ? '${p.title.substring(0, 30)}…' : p.title}"';
    }
  }
  return null;
}

/// "₹12,000" -> 12000. Null when it is not an amount.
num? _amount(String s) {
  final n = num.tryParse(s.replaceAll(RegExp(r'[₹,\s]'), ''));
  return n == null || n <= 0 || n > 100000000 ? null : n;
}

/// One choice per line: "Name | note | usual price | offer price". Everything
/// after the name is optional. Check with [validateOptions] first.
List<CampaignOption> parseOptions(String text) => [
  for (final p in _lines(text))
    CampaignOption(
      p[0],
      note: p.length > 1 ? p[1] : '',
      price: p.length > 2 ? _amount(p[2]) : null,
      offerPrice: p.length > 3 ? _amount(p[3]) : null,
    ),
];

String formatOptions(List<CampaignOption> options) => options
    .map((o) {
      final parts = [
        o.name,
        o.note,
        '${o.price ?? ''}',
        '${o.offerPrice ?? ''}',
      ];
      while (parts.length > 1 && parts.last.isEmpty) {
        parts.removeLast();
      }
      return parts.join(' | ');
    })
    .join('\n');

String? validateOptions(String? text) {
  final lines = _lines(text ?? '');
  if (lines.length > maxCampaignOptions) {
    return 'Use at most $maxCampaignOptions lines';
  }
  for (final p in lines) {
    if (p[0].isEmpty) return 'Start each line with a name';
    if (p[0].length > 60 || (p.length > 1 && p[1].length > 120)) {
      return 'Too long: keep names and notes short';
    }
    if (p.length > 4) return 'Use at most 4 parts per line, split by |';
    for (final price in p.skip(2)) {
      if (price.isNotEmpty && _amount(price) == null) {
        return '"$price" is not a price';
      }
    }
    if (p.length == 4 && p[3].isNotEmpty) {
      final usual = _amount(p[2]);
      if (usual == null) return 'Give the usual price of "${p[0]}" too';
      if (_amount(p[3])! >= usual) {
        return 'The offer price of "${p[0]}" must be lower';
      }
    }
  }
  return null;
}

/// What stops [c] from being saved, or null. The text fields are checked by
/// the form; this covers the dates.
String? validateCampaignDates(Campaign c) {
  if (c.endsOn.isBefore(c.startsOn)) {
    return 'The last day is before the first day.';
  }
  if (c.design != CampaignDesign.booking) return null;
  final from = c.visitsFrom, to = c.visitsTo;
  if (from == null || to == null) return 'Choose the days for visits.';
  if (to.isBefore(from)) return 'The last visit day is before the first.';
  if (to.difference(from) > maxVisitSpan) {
    return 'Visits can cover at most one month.';
  }
  return null;
}
