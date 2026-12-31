import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One editable area of the public site.
class CmsSection {
  const CmsSection(this.title, this.description, this.path, this.icon);
  final String title;
  final String description;
  final String path;
  final IconData icon;
}

/// Sections listed on `/admin/cms`, in order.
const cmsSections = <CmsSection>[
  CmsSection(
    'Website text',
    'Every heading, button, label and message, and your contact details',
    '/admin/cms/text',
    Icons.edit_note,
  ),
  CmsSection(
    'Home page top section',
    'The big photo or video behind the headline',
    '/admin/cms/hero',
    Icons.wallpaper_outlined,
  ),
  CmsSection(
    'Home page video',
    'The tank video beside "What we create"',
    '/admin/cms/home-video',
    Icons.smart_display_outlined,
  ),
  CmsSection(
    'About page',
    'Founder profile, milestones and press highlights',
    '/admin/cms/about',
    Icons.person_outline,
  ),
  CmsSection(
    'Portfolio',
    'Completed tank projects shown on the Portfolio page',
    '/admin/cms/portfolio',
    Icons.collections_outlined,
  ),
  CmsSection(
    'Gallery',
    'Photos and videos on the Gallery page',
    '/admin/cms/gallery',
    Icons.photo_library_outlined,
  ),
  CmsSection(
    'Before & after',
    'Transformation photo pairs for the slider',
    '/admin/cms/transformations',
    Icons.compare_outlined,
  ),
  CmsSection(
    'AMC plans',
    'Maintenance plan tiers and their features',
    '/admin/cms/amc',
    Icons.build_outlined,
  ),
];

/// `/admin/cms`: a menu of the site content the admin can edit.
class CmsHomePage extends StatelessWidget {
  const CmsHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Site content',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          for (final s in cmsSections)
            Card(
              child: ListTile(
                key: Key('cms-${s.path.split('/').last}'),
                leading: Icon(s.icon),
                title: Text(s.title),
                subtitle: Text(s.description),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go(s.path),
              ),
            ),
        ],
      ),
    );
  }
}
