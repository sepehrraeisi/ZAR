import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/domain/zar_domain_models.dart';

void main() {
  test('zarAppendDocumentActivity caps at forty newest events', () {
    final seed = List<ZarDocumentActivityEvent>.generate(
      40,
      (index) => ZarDocumentActivityEvent(
        kind: ZarDocumentActivityKind.update,
        actorUserId: 'u1',
        at: DateTime.utc(2026, 1, 1).add(Duration(minutes: index)),
        summary: 'رویداد $index',
      ),
    );
    final next = zarAppendDocumentActivity(
      previous: seed,
      event: ZarDocumentActivityEvent(
        kind: ZarDocumentActivityKind.cancel,
        actorUserId: 'u2',
        at: DateTime.utc(2026, 2, 1),
        summary: 'لغو معامله',
      ),
    );
    expect(next, hasLength(40));
    expect(next.first.summary, 'رویداد 1');
    expect(next.last.kind, ZarDocumentActivityKind.cancel);
    expect(next.last.actorUserId, 'u2');
  });

  test('activity event round-trips through map', () {
    final event = ZarDocumentActivityEvent(
      kind: ZarDocumentActivityKind.complete,
      actorUserId: 'actor',
      at: DateTime.utc(2026, 11, 30, 12, 30),
      summary: 'انجام تعهد',
      deviceRef: const ZarDeviceRef(
        installationId: 'abc123',
        label: 'Samsung',
      ),
    );
    final restored = ZarDocumentActivityEvent.fromMap(event.toMap());
    expect(restored.kind, ZarDocumentActivityKind.complete);
    expect(restored.actorUserId, 'actor');
    expect(restored.summary, 'انجام تعهد');
    expect(restored.deviceRef?.label, 'Samsung');
    expect(restored.at.toUtc(), DateTime.utc(2026, 11, 30, 12, 30));
  });
}
