/// Allow-list of cloud hosts the proxy may forward to.
class CloudHostRule {
  const CloudHostRule._();

  static final _label = r'[a-z0-9]([a-z0-9-]*[a-z0-9])?';
  static final _suplaOrg = RegExp('^$_label(\\.$_label)*\\.supla\\.org\$');

  /// True for `cloud.supla.org` and valid lower-case `*.supla.org` hosts,
  /// with no port or user info.
  static bool allows(String host) => _suplaOrg.hasMatch(host);
}
