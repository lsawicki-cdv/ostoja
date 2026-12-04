import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';

import 'fake_channel_repository.dart';

void main() {
  test('trims the caption and renames', () async {
    final repo = FakeChannelRepository();
    await RenameChannel(repo)(4, '  Salon  ');
    expect(repo.renamed, [(4, 'Salon')]);
  });

  for (final caption in ['', '   ', '\n\t']) {
    test('refuses blank caption "${caption.trim()}" without a call', () {
      final repo = FakeChannelRepository();
      expect(RenameChannel(repo)(4, caption), throwsA(isA<InvalidCaption>()));
      expect(repo.renamed, isEmpty);
    });
  }

  test('refuses 101 code points without a call', () async {
    final repo = FakeChannelRepository();
    await expectLater(
      RenameChannel(repo)(4, 'a' * 101),
      throwsA(isA<InvalidCaption>()),
    );
    expect(repo.renamed, isEmpty);
  });

  test('accepts 100 code points, counting an emoji as one', () async {
    final repo = FakeChannelRepository();
    final caption = '${'a' * 99}😀';
    expect(caption.length, 101);
    await RenameChannel(repo)(4, caption);
    expect(repo.renamed, [(4, caption)]);
  });

  test('refuses 100 plain plus an emoji (101 code points)', () async {
    final repo = FakeChannelRepository();
    await expectLater(
      RenameChannel(repo)(4, '${'a' * 100}😀'),
      throwsA(isA<InvalidCaption>()),
    );
    expect(repo.renamed, isEmpty);
  });
}
