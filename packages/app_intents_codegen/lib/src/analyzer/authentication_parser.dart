import 'package:analyzer/dart/constant/value.dart';

import '../models/intent_info.dart';

/// Parses the `authenticationPolicy` `IntentAuthentication` enum value.
IntentAuthenticationType? parseAuthenticationPolicy(DartObject? field) {
  if (field == null || field.isNull) {
    return null;
  }
  switch (field.getField('index')?.toIntValue()) {
    case 0:
      return IntentAuthenticationType.alwaysAllowed;
    case 1:
      return IntentAuthenticationType.requiresAuthentication;
    case 2:
      return IntentAuthenticationType.requiresLocalDeviceAuthentication;
    default:
      return null;
  }
}
