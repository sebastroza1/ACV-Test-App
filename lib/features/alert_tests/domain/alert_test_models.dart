class AlertTestInput {
  const AlertTestInput({
    required this.userFirstName,
    required this.userLastName,
    required this.userPhone,
    required this.emergencyContactName,
    required this.emergencyContactPhone,
    required this.relationship,
    required this.hasSmsConsent,
    this.reason = 'emergencia detectada',
  });

  final String userFirstName;
  final String userLastName;
  final String userPhone;
  final String emergencyContactName;
  final String emergencyContactPhone;
  final String relationship;
  final bool hasSmsConsent;
  final String reason;

  String get userFullName => '$userFirstName $userLastName'.trim();
}

class AlertTestLocation {
  const AlertTestLocation._({
    required this.description,
    required this.smsValue,
  });

  factory AlertTestLocation.available({
    required double latitude,
    required double longitude,
  }) {
    final String coordinates = '$latitude,$longitude';
    return AlertTestLocation._(
      description: 'Ubicación aproximada disponible: $coordinates',
      smsValue: 'https://maps.google.com/?q=$coordinates',
    );
  }

  factory AlertTestLocation.unavailable([String? reason]) {
    return AlertTestLocation._(
      description: reason ?? 'Ubicación no disponible en este momento.',
      smsValue: 'Ubicación no disponible en este momento.',
    );
  }

  final String description;
  final String smsValue;
}

enum AlertTestStatus {
  preparing('Preparando alerta.'),
  requestingPermissions('Solicitando permisos.'),
  gettingLocation('Obteniendo ubicación.'),
  locationPermissionDenied('Permiso ubicación denegado.'),
  sendingSms('Enviando SMS.'),
  smsSent('SMS enviado correctamente.'),
  smsPermissionDenied('Permiso SMS denegado.'),
  smsError('Error al enviar SMS.'),
  iosUnavailable('El envío automático de SMS no está disponible en iOS.'),
  preview('Alarma de prueba lista. No se enviará ningún SMS.'),
  finished('Alerta finalizada por el usuario.');

  const AlertTestStatus(this.label);
  final String label;
}
