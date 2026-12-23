import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/cloud_account_verifier.dart';
import 'package:ostoja_mobile/use_cases/check_saved_token.dart';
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

final _account = CloudAccount(
  baseUrl: Uri.parse('https://cloud.example'),
  token: 'test-token',
);

void main() {
  test('returns when the scopes are granted', () async {
    await CheckSavedToken(_Verifier({...requiredScopes, 'extra'}))(_account);
  });

  test('throws MissingScopes naming the missing one', () async {
    final check = CheckSavedToken(
      _Verifier(requiredScopes.difference({'channels_rw'})),
    );
    await expectLater(
      check(_account),
      throwsA(
        isA<MissingScopes>().having((e) => e.missing, 'missing', {
          'channels_rw',
        }),
      ),
    );
  });

  test(
    'today\'s four scopes miss the scene, group and schedule ones',
    () async {
      final check = CheckSavedToken(
        _Verifier({'channels_r', 'channels_rw', 'channels_ea', 'locations_r'}),
      );
      await expectLater(
        check(_account),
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
    final check = CheckSavedToken(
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
    );
    await expectLater(
      check(_account),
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
    final check = CheckSavedToken(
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
    );
    await expectLater(
      check(_account),
      throwsA(
        isA<MissingScopes>().having((e) => e.missing, 'missing', {
          'iodevices_r',
          'clientapps_r',
          'accessids_r',
          'account_r',
        }),
      ),
    );
  });

  for (final error in <DomainError>[
    const Unauthorized('no'),
    const NotReachable('no'),
    const ServerError('no'),
  ]) {
    test('passes ${error.runtimeType} through', () async {
      await expectLater(
        CheckSavedToken(_Verifier(error))(_account),
        throwsA(
          isA<DomainError>().having(
            (e) => e.runtimeType,
            't',
            error.runtimeType,
          ),
        ),
      );
    });
  }
}
