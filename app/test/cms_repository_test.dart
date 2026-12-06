import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cms/cms_models.dart';
import 'package:goldfish_aquarium/features/cms/cms_repository.dart';

class Call {
  Call(this.table, this.publishedOnly);
  final String table;
  final bool publishedOnly;
}

CmsRepository repo(
  Map<String, List<Map<String, dynamic>>> data, [
  List<Call>? calls,
]) => CmsRepository((table, {publishedOnly = false}) async {
  calls?.add(Call(table, publishedOnly));
  return data[table] ?? [];
});

void main() {
  test('founder maps a filled row', () async {
    final f = await repo({
      'founder_profile': [
        {
          'name': 'Suraj',
          'headline': 'Aquarist',
          'bio': 'Bio',
          'photo_path': 'p.webp',
        },
      ],
    }).founder();
    expect(f!.name, 'Suraj');
    expect(f.photoPath, 'p.webp');
    expect(f.credentials, isNull);
  });

  test('founder is null when missing or still the empty seed row', () async {
    expect(await repo({}).founder(), isNull);
    expect(
      await repo({
        'founder_profile': [
          {'name': '', 'headline': null, 'bio': null},
        ],
      }).founder(),
      isNull,
    );
  });

  test('milestones and press map rows', () async {
    final r = repo({
      'milestones': [
        {'label': 'Tanks built', 'value': 250, 'suffix': '+'},
        {'label': 'Years', 'value': 8, 'suffix': null},
      ],
      'press_highlights': [
        {
          'title': 'Featured',
          'source': 'Times',
          'url': 'https://x.test',
          'published_on': '2025-03-04',
        },
        {'title': 'No date'},
      ],
    });
    final m = await r.milestones();
    expect(m.map((e) => e.value), [250, 8]);
    expect(m[1].suffix, '');
    final p = await r.press();
    expect(p.first.publishedOn!.year, 2025);
    expect(p[1].url, isNull);
  });

  test('portfolio requests published rows and filters by style', () async {
    final calls = <Call>[];
    final r = repo({
      'portfolio_projects': [
        {'id': '1', 'title': 'A', 'style': 'dutch'},
        {'id': '2', 'title': 'B', 'style': 'marine_reef', 'tank_size': '4ft'},
      ],
    }, calls);
    expect((await r.portfolio()).length, 2);
    final reef = await r.portfolio(style: PortfolioStyle.marineReef);
    expect(reef.single.title, 'B');
    expect(reef.single.tankSize, '4ft');
    expect(
      calls.every((c) => c.table == 'portfolio_projects' && c.publishedOnly),
      isTrue,
    );
  });

  test(
    'transformations and AMC tiers map rows; features tolerate bad json',
    () async {
      final calls = <Call>[];
      final r = repo({
        'transformations': [
          {
            'id': 't',
            'before_path': 'b.webp',
            'after_path': 'a.webp',
            'caption': 'Cap',
          },
        ],
        'amc_tiers': [
          {
            'id': '1',
            'name': 'Basic',
            'price_text': '₹999/mo',
            'features': ['Water test', 'Filter clean', 5],
          },
          {
            'id': '2',
            'name': 'Odd',
            'features': {'not': 'a list'},
          },
        ],
      }, calls);
      final t = await r.transformations();
      expect(t.single.afterPath, 'a.webp');
      final tiers = await r.amcTiers();
      expect(tiers[0].features, ['Water test', 'Filter clean']);
      expect(tiers[1].features, isEmpty);
      expect(calls.every((c) => c.publishedOnly), isTrue);
    },
  );

  test('unknown style falls back instead of crashing', () {
    final p = PortfolioProject.fromJson({
      'id': '1',
      'title': 'X',
      'style': 'weird',
    });
    expect(p.style, PortfolioStyle.goldfishBiotope);
  });
}
