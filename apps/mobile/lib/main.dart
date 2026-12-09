import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'entry/adapters/file_history_store.dart';
import 'entry/adapters/secure_access_token_store.dart';
import 'entry/adapters/supla_password_sign_in_client.dart';
import 'entry/config/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final support = await getApplicationSupportDirectory();
  runApp(
    OstojaApp(
      store: SecureAccessTokenStore(const FlutterSecureStorage()),
      clientFactory: restClientFactory,
      passwordSignInFactory: () =>
          SuplaPasswordSignInClient(allowCleartext: kDebugMode),
      historyStoreFactory: () => FileHistoryStore(support),
      // Cleartext only in debug builds, for the emulator's fake cloud.
      allowCleartext: kDebugMode,
    ),
  );
}
