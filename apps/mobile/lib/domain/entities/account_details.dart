/// A null field means the cloud gave no usable value.
class AccountDetails {
  const AccountDetails({
    this.email,
    this.timezone,
    this.locale,
    this.devicesRegistrationUntil,
    this.clientAppsRegistrationUntil,
  });

  final String? email;
  final String? timezone;
  final String? locale;

  /// Null when adding devices is off.
  final DateTime? devicesRegistrationUntil;

  /// Null when adding client apps is off.
  final DateTime? clientAppsRegistrationUntil;
}
