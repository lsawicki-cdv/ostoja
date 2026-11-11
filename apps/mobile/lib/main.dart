import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'entry/adapters/secure_access_token_store.dart';
import 'entry/adapters/supla_cloud_rest_client.dart';
import 'entry/config/app.dart';

void main() {
  runApp(
    OstojaApp(
      store: SecureAccessTokenStore(const FlutterSecureStorage()),
      clientFactory: (account) {
        final client = SuplaCloudRestClient(account);
        return (repository: client, verifier: client);
      },
      // Cleartext only in debug builds, for the emulator's fake cloud.
      allowCleartext: kDebugMode,
    ),
  );
}
