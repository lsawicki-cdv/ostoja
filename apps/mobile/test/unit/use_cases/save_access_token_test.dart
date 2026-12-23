import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/cloud_account_verifier.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';

class _Verifier implements CloudAccountVerifier {
  _Verifier(this.result);
  final Object result;

  @override
  Future<Set<String>> verify(CloudAccount account) async {
    final r = result;
    if (r is Exception) throw r;
    return r as Set<String>;
  }
}

class _Store implements AccessTokenStore {
  CloudAccount? saved;

  @override
  Future<CloudAccount?> load() async => saved;
  @override
  Future<void> save(CloudAccount account) async => saved = account;
  @override
  Future<String> installId() async => 'a1b2c3d4';
  @override
  Future<void> clear() async => saved = null;
}

final _account = CloudAccount(
  baseUrl: Uri.parse('https://cloud.example'),
  token: 'test-token',
);

void main() {
  test('requiredScopes is the fourteen of ADR-0024', () {
    expect(requiredScopes, {
      'channels_r',
      'channels_rw',
      'channels_ea',
      'locations_r',
      'scenes_r',
      'scenes_ea',
      'channelgroups_r',
      'channelgroups_ea',
      'schedules_r',
      'schedules_rw',
      'iodevices_r',
      'clientapps_r',
      'accessids_r',
      'account_r',
    });
  });

  test(
    'today\'s four scopes miss the scene, group and schedule scopes',
    () async {
      final useCase = SaveAccessToken(
        _Verifier({'channels_r', 'channels_rw', 'channels_ea', 'locations_r'}),
        _Store(),
      );
      await expectLater(
        useCase(_account),
        throwsA(
          isA<MissingScopes>().having((e) => e.missing, 'missing', {
            'scenes_r',
            'scenes_ea',
            'channelgroups_r',
            'channelgroups_ea',
            'schedules_r',
            'schedules_rw',
            'iodevices_r',
            'clientapps_r',
            'accessids_r',
            'account_r',
          }),
        ),
      );
    },
  );

  test('an eight-scope token misses the schedule scopes', () async {
    final useCase = SaveAccessToken(
      _Verifier({
        'channels_r',
        'channels_rw',
        'channels_ea',
        'locations_r',
        'scenes_r',
        'scenes_ea',
        'channelgroups_r',
        'channelgroups_ea',
      }),
      _Store(),
    );
    await expectLater(
      useCase(_account),
      throwsA(
        isA<MissingScopes>().having((e) => e.missing, 'missing', {
          'schedules_r',
          'schedules_rw',
          'iodevices_r',
          'clientapps_r',
          'accessids_r',
          'account_r',
        }),
      ),
    );
  });

  test('the ten old scopes miss the four new ones', () async {
    final store = _Store();
    final useCase = SaveAccessToken(
      _Verifier({
        'channels_r',
        'channels_rw',
        'channels_ea',
        'locations_r',
        'scenes_r',
        'scenes_ea',
        'channelgroups_r',
        'channelgroups_ea',
        'schedules_r',
        'schedules_rw',
      }),
      store,
    );
    await expectLater(
      useCase(_account),
      throwsA(
        isA<MissingScopes>().having((e) => e.missing, 'missing', {
          'iodevices_r',
          'clientapps_r',
          'accessids_r',
          'account_r',
        }),
      ),
    );
    expect(store.saved, isNull);
  });

  test('refuses a token lacking only channels_rw', () async {
    final store = _Store();
    final useCase = SaveAccessToken(
      _Verifier(requiredScopes.difference({'channels_rw'})),
      store,
    );
    await expectLater(
      useCase(_account),
      throwsA(
        isA<MissingScopes>().having((e) => e.missing, 'missing', {
          'channels_rw',
        }),
      ),
    );
    expect(store.saved, isNull);
  });

  test('missingScopesText names the sorted scopes and the remedy', () {
    expect(
      missingScopesText(const MissingScopes({'channels_rw'})),
      'The token lacks required scopes: channels_rw. '
      'Make a new token in Supla Cloud and sign in with it.',
    );
    expect(
      missingScopesText(const MissingScopes({'locations_r', 'channels_ea'})),
      contains('channels_ea, locations_r.'),
    );
  });

  test('names the missing scopes and saves nothing', () async {
    final store = _Store();
    final useCase = SaveAccessToken(_Verifier({'channels_r'}), store);
    await expectLater(
      useCase(_account),
      throwsA(
        isA<MissingScopes>().having((e) => e.missing, 'missing', {
          'channels_rw',
          'channels_ea',
          'locations_r',
          'scenes_r',
          'scenes_ea',
          'channelgroups_r',
          'channelgroups_ea',
          'schedules_r',
          'schedules_rw',
          'iodevices_r',
          'clientapps_r',
          'accessids_r',
          'account_r',
        }),
      ),
    );
    expect(store.saved, isNull);
  });

  test('passes Unauthorized through and saves nothing', () async {
    final store = _Store();
    final useCase = SaveAccessToken(_Verifier(const Unauthorized('no')), store);
    await expectLater(useCase(_account), throwsA(isA<Unauthorized>()));
    expect(store.saved, isNull);
  });

  test('saves the account when all scopes are present', () async {
    final store = _Store();
    final useCase = SaveAccessToken(
      _Verifier({...requiredScopes, 'extra'}),
      store,
    );
    await useCase(_account);
    expect(store.saved, _account);
  });
}
