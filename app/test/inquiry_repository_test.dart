import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_models.dart';
import 'package:goldfish_aquarium/features/leads/inquiry_repository.dart';

class Recorder {
  final rows = <Map<String, dynamic>>[];
  Object? failWith;

  InquiryRepository get repo => InquiryRepository((row) async {
    if (failWith != null) throw failWith!;
    rows.add(row);
  });
}

void main() {
  const valid = InquiryRequest(name: 'Asha', phone: '+91 98765 43210');

  group('enum values match the database checks', () {
    test('service categories', () {
      expect(ServiceCategory.values.map((c) => c.dbValue), [
        'Custom Aquascape Build',
        'Paludarium/Terrarium Build',
        'Maintenance/AMC',
        'Plants & Supplies',
        'General',
      ]);
    });
    test('time slots', () {
      expect(PreferredSlot.values.map((s) => s.dbValue), [
        'Morning 09:00-12:00',
        'Afternoon 12:00-17:00',
        'Evening 17:00-20:00',
      ]);
    });
  });

  group('submit', () {
    test('minimal form: only required columns plus defaults', () async {
      final r = Recorder();
      expect(await r.repo.submit(valid), SubmitOutcome.sent);
      expect(r.rows.single, {
        'name': 'Asha',
        'phone': '+91 98765 43210',
        'service_category': 'General',
        'source': 'inquiry',
      });
    });

    test('full form maps every field', () async {
      final r = Recorder();
      await r.repo.submit(
        const InquiryRequest(
          name: ' Asha ',
          phone: ' 9876543210 ',
          email: ' a@b.co ',
          serviceCategory: ServiceCategory.customAquascapeBuild,
          message: ' A 4ft reef tank ',
          preferredSlot: PreferredSlot.evening,
          source: InquirySource.callback,
        ),
      );
      expect(r.rows.single, {
        'name': 'Asha',
        'phone': '9876543210',
        'email': 'a@b.co',
        'service_category': 'Custom Aquascape Build',
        'message': 'A 4ft reef tank',
        'preferred_slot': 'Evening 17:00-20:00',
        'source': 'callback',
      });
    });

    test(
      'blank email and message are left out, not sent as empty strings',
      () async {
        final r = Recorder();
        await r.repo.submit(
          const InquiryRequest(
            name: 'Asha',
            phone: '9876543210',
            email: '  ',
            message: '',
          ),
        );
        expect(r.rows.single.containsKey('email'), isFalse);
        expect(r.rows.single.containsKey('message'), isFalse);
      },
    );

    test('never sends fields a visitor must not control', () async {
      final r = Recorder();
      await r.repo.submit(valid);
      for (final k in ['status', 'is_read', 'id', 'created_at', 'updated_at']) {
        expect(r.rows.single.containsKey(k), isFalse, reason: k);
      }
    });
  });

  group('honeypot', () {
    test('filled decoy: nothing saved, reported as ignored', () async {
      final r = Recorder();
      final out = await r.repo.submit(
        const InquiryRequest(
          name: 'Bot',
          phone: '9876543210',
          honeypot: 'http://spam.example',
        ),
      );
      expect(out, SubmitOutcome.ignoredAsBot);
      expect(r.rows, isEmpty);
    });
    test('a whitespace-only decoy still counts as empty', () async {
      final r = Recorder();
      final out = await r.repo.submit(
        const InquiryRequest(
          name: 'Asha',
          phone: '9876543210',
          honeypot: '   ',
        ),
      );
      expect(out, SubmitOutcome.sent);
    });
    test('bot check happens before validation (a bot gets no hints)', () async {
      final r = Recorder();
      final out = await r.repo.submit(
        const InquiryRequest(name: '', phone: 'x', honeypot: 'spam'),
      );
      expect(out, SubmitOutcome.ignoredAsBot);
    });
  });

  group('bad input is refused before reaching the database', () {
    for (final (label, req) in [
      ('blank name', const InquiryRequest(name: '  ', phone: '9876543210')),
      ('long name', InquiryRequest(name: 'x' * 101, phone: '9876543210')),
      ('blank phone', const InquiryRequest(name: 'A', phone: '')),
      ('bad phone', const InquiryRequest(name: 'A', phone: 'abc')),
      (
        'long email',
        InquiryRequest(
          name: 'A',
          phone: '9876543210',
          email: '${'x' * 260}@b.co',
        ),
      ),
      (
        'long message',
        InquiryRequest(name: 'A', phone: '9876543210', message: 'x' * 2001),
      ),
    ]) {
      test(label, () async {
        final r = Recorder();
        await expectLater(r.repo.submit(req), throwsArgumentError);
        expect(r.rows, isEmpty);
      });
    }

    test('a 2000-character message is accepted', () async {
      final r = Recorder();
      await r.repo.submit(
        InquiryRequest(name: 'A', phone: '9876543210', message: 'x' * 2000),
      );
      expect(r.rows, hasLength(1));
    });
  });

  group('failures', () {
    test('the hourly database limit becomes a friendly exception', () async {
      final r = Recorder()
        ..failWith = Exception('Too many requests, please try later');
      await expectLater(
        r.repo.submit(valid),
        throwsA(isA<TooManyRequestsException>()),
      );
    });

    test('the friendly message does not leak database text', () {
      expect(
        const TooManyRequestsException().message,
        isNot(contains('Postgrest')),
      );
      expect(const TooManyRequestsException().message, contains('WhatsApp'));
    });

    test('other errors propagate unchanged', () async {
      final r = Recorder()..failWith = StateError('offline');
      await expectLater(r.repo.submit(valid), throwsStateError);
    });
  });
}
