import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'entry/adapters/file_history_store.dart';
import 'entry/adapters/secure_access_token_store.dart';
import 'entry/adapters/secure_live_identity_store.dart';
import 'entry/adapters/secure_settings_store.dart';
import 'entry/adapters/srpc/supla_srpc_client.dart';
import 'entry/adapters/supla_password_sign_in_client.dart';
import 'entry/config/app.dart';
import 'entry/flutter/about/font_licence.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicence();
  final support = await getApplicationSupportDirectory();
  final ca = await rootBundle.load('assets/certs/supla_org_ca.crt');
  final suplaContext = SuplaSrpcClient.suplaContext(ca.buffer.asUint8List());
  runApp(
    OstojaApp(
      store: SecureAccessTokenStore(const FlutterSecureStorage()),
      settingsStore: SecureSettingsStore(const FlutterSecureStorage()),
      liveIdentityStore: SecureLiveIdentityStore(const FlutterSecureStorage()),
      liveRegistrationFactory: () => SuplaSrpcClient(context: suplaContext),
      liveSourceFactory: () => SuplaSrpcClient(context: suplaContext),
      clientFactory: restClientFactory,
      passwordSignInFactory: () =>
          SuplaPasswordSignInClient(allowCleartext: kDebugMode),
      historyStoreFactory: () => FileHistoryStore(support),
      // Cleartext only in debug builds, for the emulator's fake cloud.
      allowCleartext: kDebugMode,
    ),
  );
}
