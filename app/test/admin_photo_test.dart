import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/core/media/file_picker.dart';
import 'package:goldfish_aquarium/core/media/image_processor.dart';
import 'package:goldfish_aquarium/core/media/media_repository.dart';
import 'package:goldfish_aquarium/core/media/media_url.dart';
import 'package:goldfish_aquarium/core/media/upload_pipeline.dart';
import 'package:goldfish_aquarium/features/admin/cms/admin_cms_repository.dart';
import 'package:goldfish_aquarium/features/admin/cms/portfolio_admin_page.dart';
import 'package:goldfish_aquarium/shared/admin_image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// Holds each upload until the test lets it finish.
class _HeldBackend implements StorageBackend {
  Completer<void> gate = Completer<void>();

  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required int cacheSeconds,
  }) => gate.future;

  @override
  String publicUrl(String bucket, String path) =>
      'https://cdn.test/$bucket/$path';
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

final _preview = find.byKey(const Key('project-image'));
final _title = find.byKey(const Key('project-title'));

Image _imageIn(WidgetTester tester, Finder scope) => tester.widget<Image>(
  find.descendant(of: scope, matching: find.byType(Image)),
);

/// Opens Add project on a sideways tablet, types a title, starts an upload.
Future<_HeldBackend> _startUpload(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1180, 820));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final backend = _HeldBackend();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        adminCmsRepositoryProvider.overrideWithValue(
          AdminCmsRepository(
            fetchRows: (_) async => [],
            insertRow: (_, _) async {},
            updateRow: (_, _, _) async => 1,
            deleteRow: (_, _) async => 1,
          ),
        ),
        mediaUrlProvider.overrideWithValue((p) => 'https://cdn.test/$p'),
        imageUploadPipelineProvider.overrideWithValue(
          ImageUploadPipeline(
            repository: MediaRepository(backend),
            compress: (b, {inputMimeType}) async => CompressedImage(
              bytes: _png,
              mimeType: 'image/webp',
              width: 1,
              height: 1,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: PortfolioAdminPage(
            picker: () async => PickedFile(
              name: 'p.png',
              sizeBytes: _png.length,
              mimeType: 'image/png',
              readBytes: () async => _png,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('add-project')));
  await tester.pumpAndSettle();
  await tester.enterText(_title, 'My fish tank');
  await tester.tap(find.text('Upload photo'));
  // Not pumpAndSettle: the progress spinner never settles.
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  return backend;
}

Future<void> _finishUpload(WidgetTester tester) async {
  final backend = await _startUpload(tester);
  backend.gate.complete();
  await tester.pumpAndSettle();
}

double _scale(WidgetTester tester) => tester
    .widget<Transform>(
      find
          .descendant(
            of: find.byType(InteractiveViewer),
            matching: find.byType(Transform),
          )
          .first,
    )
    .transform
    .getMaxScaleOnAxis();

/// Moves two fingers, centred on [center], from [from] to [to] pixels apart.
Future<void> _pinch(
  WidgetTester tester,
  Offset center,
  double from,
  double to,
) async {
  final a = await tester.startGesture(center - Offset(from / 2, 0), pointer: 7);
  final b = await tester.startGesture(center + Offset(from / 2, 0), pointer: 8);
  for (var i = 1; i <= 10; i++) {
    final d = from + (to - from) * i / 10;
    await a.moveTo(center - Offset(d / 2, 0));
    await b.moveTo(center + Offset(d / 2, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await a.up();
  await b.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the whole photo keeps its frame when the upload finishes', (
    tester,
  ) async {
    final backend = await _startUpload(tester);
    expect(find.text('Uploading…'), findsOneWidget);
    expect(find.byKey(const Key('upload-preview')), findsNothing);
    final frame = tester.getRect(_preview);
    final during = _imageIn(tester, _preview);
    expect(during.fit, BoxFit.contain);

    backend.gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('Replace photo'), findsOneWidget);
    expect(find.byKey(const Key('remove-image')), findsOneWidget);
    expect(tester.getRect(_preview).size, frame.size);
    final after = _imageIn(tester, _preview);
    expect(after.fit, BoxFit.contain);
    expect(after.image, during.image);
  });

  testWidgets('removing the photo also removes the uploaded note', (
    tester,
  ) async {
    await _finishUpload(tester);
    expect(find.textContaining('Press Save'), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-image')));
    await tester.pumpAndSettle();
    expect(_preview, findsNothing);
    expect(find.textContaining('Press Save'), findsNothing);
  });

  testWidgets('a failed upload takes its preview away', (tester) async {
    final backend = await _startUpload(tester);
    expect(_preview, findsOneWidget);
    backend.gate.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(_preview, findsNothing);
    expect(find.textContaining('Upload failed'), findsOneWidget);
    expect(find.text('My fish tank'), findsOneWidget);
  });

  testWidgets('the viewer zooms by pinch and never below the fitted photo', (
    tester,
  ) async {
    await _finishUpload(tester);
    await tester.tap(_preview);
    await tester.pumpAndSettle();
    final viewer = find.byType(InteractiveViewer);
    expect(_imageIn(tester, viewer).fit, BoxFit.contain);
    expect(_scale(tester), 1);

    final center = tester.getCenter(viewer);
    await _pinch(tester, center, 80, 240);
    expect(_scale(tester), greaterThan(1.5));
    final close = find.byTooltip('Close');
    expect(close.hitTestable(), findsOneWidget);
    // The tap area, which is larger than the visible button.
    final button = find.ancestor(of: close, matching: find.byType(IconButton));
    expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));

    await _pinch(tester, center, 400, 40);
    expect(_scale(tester), moreOrLessEquals(1, epsilon: 0.001));
  });

  testWidgets('closing a zoomed photo keeps the form; reopening is fitted', (
    tester,
  ) async {
    await _finishUpload(tester);
    final frame = tester.getRect(_preview);
    await tester.tap(_preview);
    await tester.pumpAndSettle();
    final center = tester.getCenter(find.byType(InteractiveViewer));
    await _pinch(tester, center, 80, 240);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveViewer), findsNothing);
    expect(tester.getRect(_preview), frame);
    expect(find.text('My fish tank'), findsOneWidget);

    await tester.tap(_preview);
    await tester.pumpAndSettle();
    expect(_scale(tester), 1);
  });
}
