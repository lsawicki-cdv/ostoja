import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'entry/adapters/supla_password_sign_in_client.dart';
import 'entry/adapters/web/browser_storage.dart';
import 'entry/adapters/web/memory_history_store.dart';
import 'entry/adapters/web/no_live_identity_store.dart';
import 'entry/adapters/web/proxy_routing_client.dart';
import 'entry/adapters/web/session_access_token_store.dart';
import 'entry/adapters/web/web_settings_store.dart';
import 'entry/config/app.dart';
import 'entry/flutter/about/font_licence.dart';

/// The web composition root: every cloud request goes through the page's own
/// origin (the local proxy), the token lives in the tab's session storage and
/// the history in memory.
void main() {
  registerFontLicence();
  http.Client newHttpClient() =>
      ProxyRoutingClient(http.Client(), origin: Uri.base.origin);
  runApp(
    OstojaApp(
      store: SessionAccessTokenStore(
        BrowserStorage.session(),
        BrowserStorage.local(),
      ),
      settingsStore: WebSettingsStore(BrowserStorage.local()),
      liveIdentityStore: NoLiveIdentityStore(),
      clientFactory: restClientFactoryWith(newHttpClient),
      passwordSignInFactory: () => SuplaPasswordSignInClient(
        httpClient: newHttpClient(),
        allowCleartext: false,
      ),
      historyStoreFactory: MemoryHistoryStore.new,
      allowCleartext: false,
      allowOtherServer: false,
    ),
  );
}
