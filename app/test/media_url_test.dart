import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';

void main() {
  test('builds the public bucket URL', () {
    expect(
      publicMediaUrl('https://x.supabase.co', 'items/a.webp'),
      'https://x.supabase.co/storage/v1/object/public/public-media/items/a.webp',
    );
  });
  test('tolerates a trailing slash and a leading slash', () {
    expect(
      publicMediaUrl('https://x.supabase.co/', '/items/a.webp'),
      'https://x.supabase.co/storage/v1/object/public/public-media/items/a.webp',
    );
  });
  test('demo/ paths are served by the site itself, from its root', () {
    expect(
      publicMediaUrl(
        'https://x.supabase.co',
        'demo/hero.jpg',
        siteBase: Uri.parse('https://scafolia.in/catalog/some-item'),
      ),
      'https://scafolia.in/demo/hero.jpg',
    );
  });
  test('full URLs pass through unchanged', () {
    expect(
      publicMediaUrl('https://x.supabase.co', 'https://cdn.example.com/a.jpg'),
      'https://cdn.example.com/a.jpg',
    );
  });
}
