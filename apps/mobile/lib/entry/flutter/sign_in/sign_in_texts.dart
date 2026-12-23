import '../../../domain/repositories/password_sign_in.dart';

/// What the user reads when the cloud refuses their e-mail and password.
String signInRefusedText(SignInRefused refused) => switch (refused.reason) {
  SignInRefusal.wrongCredentials => 'Wrong e-mail or password.',
  SignInRefusal.locked =>
    'Too many failed attempts. Supla Cloud blocks sign-in for this '
        'e-mail for 20 minutes.',
  SignInRefusal.notConfirmed =>
    'This Supla account is not activated yet. Open the link in the '
        'e-mail from Supla.',
};
