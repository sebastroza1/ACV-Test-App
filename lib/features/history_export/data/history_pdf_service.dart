import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/utils/fast_visual_preferences.dart';
import '../../cardiovascular/domain/entities/cardio_models.dart';
import '../../user_profile/domain/entities/user_profile.dart';
import '../domain/entities/history_report_data.dart';
import 'history_report_builder.dart';

class HistoryPdfService {
  HistoryPdfService(this._builder);

  final HistoryReportBuilder _builder;

  Future<Uint8List> buildPdf() async {
    final HistoryReportData data = await _builder.build();
    final pw.Document document = pw.Document();
    final PdfColor blue = PdfColor.fromHex('#1E6BE3');
    final PdfColor lightBlue = PdfColor.fromHex('#EAF2FF');

    document.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          margin: const pw.EdgeInsets.fromLTRB(28, 32, 28, 36),
        ),
        footer: (pw.Context context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Página ${context.pageNumber} de ${context.pagesCount}', style: const pw.TextStyle(fontSize: 9)),
        ),
        build: (pw.Context context) => <pw.Widget>[
          _header(data, blue, lightBlue),
          _sectionTitle('Datos del usuario', blue),
          _userSection(data.profile),
          _sectionTitle('Antecedentes, hábitos y contexto clínico', blue),
          _clinicalSection(data.profile),
          _sectionTitle('Resumen cardiovascular', blue),
          _cardioSummary(data.cardioMeasurements),
          _sectionTitle('Tabla de presión arterial y pulso', blue),
          _cardioTable(data.cardioMeasurements),
          _sectionTitle('Resumen FAST global', blue),
          _fastSummary(data.fastFinalRecords),
          _sectionTitle('Detalle cronológico FAST', blue),
          _fastDetails(data.fastSessions),
          pw.SizedBox(height: 16),
          _medicalNote(),
        ],
      ),
    );
    return document.save();
  }

  pw.Widget _header(HistoryReportData data, PdfColor blue, PdfColor lightBlue) {
    final String period = data.firstRecordAt == null || data.lastRecordAt == null
        ? 'Sin registros disponibles'
        : '${_date(data.firstRecordAt!)} - ${_date(data.lastRecordAt!)}';
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(color: lightBlue, borderRadius: pw.BorderRadius.circular(10)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
        pw.Text('ACV-Test-App', style: pw.TextStyle(color: blue, fontWeight: pw.FontWeight.bold, fontSize: 13)),
        pw.SizedBox(height: 4),
        pw.Text('Informe de historial clínico y prueba FAST', style: pw.TextStyle(color: blue, fontWeight: pw.FontWeight.bold, fontSize: 20)),
        pw.Text('Registro de presión arterial, pulso y evaluación FAST', style: const pw.TextStyle(fontSize: 12)),
        pw.SizedBox(height: 8),
        pw.Text('Generado: ${_dateTime(data.generatedAt)}'),
        pw.Text('Período cubierto: $period'),
        pw.SizedBox(height: 6),
        pw.Text('Informe generado automáticamente desde la aplicación. Uso informativo y de apoyo clínico.', style: const pw.TextStyle(fontSize: 10)),
      ]),
    );
  }

  pw.Widget _sectionTitle(String text, PdfColor blue) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 16, bottom: 8),
        child: pw.Text(text, style: pw.TextStyle(color: blue, fontSize: 15, fontWeight: pw.FontWeight.bold)),
      );

  pw.Widget _userSection(UserProfile? profile) {
    return _keyValueTable(<List<String>>[
      <String>['Nombre completo', _empty(profile?.fullName)],
      <String>['Edad', profile?.age?.toString() ?? _ageFromBirthDate(profile?.birthDate)?.toString() ?? _notRegistered],
      <String>['Fecha de nacimiento', profile == null ? _notRegistered : _date(profile.birthDate)],
      <String>['Sexo', _sex(profile?.sex)],
      <String>['Teléfono', _empty(profile?.phoneNumber)],
      <String>['Contactos de emergencia', _emergencyContacts(profile)],
    ]);
  }

  pw.Widget _clinicalSection(UserProfile? profile) {
    return _keyValueTable(<List<String>>[
      <String>['Hipertensión', _yesNo(profile?.hasHypertension)],
      <String>['Diabetes', _yesNo(profile?.hasDiabetes)],
      <String>['ACV previo', _yesNo(profile?.hasPreviousStroke)],
      <String>['Enfermedad cardíaca', _yesNo(profile?.hasHeartDisease)],
      <String>['Colesterol alto', _yesNo(profile?.hasHighCholesterol)],
      <String>['Tabaquismo', _yesNo(profile?.isSmoker)],
      <String>['Consumo de alcohol', _yesNo(profile?.drinksAlcohol)],
      <String>['Actividad física', _activity(profile?.physicalActivityLevel)],
      <String>['Horas de sueño', profile?.sleepHours?.toStringAsFixed(1) ?? _notRegistered],
      <String>['Calidad de dieta', _diet(profile?.dietQuality)],
      <String>['Medicamentos relevantes', _empty(profile?.relevantMedication)],
      <String>['Alergias relevantes', _empty(profile?.relevantAllergies)],
      <String>['Observaciones clínicas', _empty(profile?.clinicalObservations)],
    ]);
  }

  pw.Widget _cardioSummary(List<CardioMeasurement> measurements) {
    if (measurements.isEmpty) return pw.Text('Sin registros disponibles');
    final List<CardioMeasurement> sorted = measurements.toList()..sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt));
    int? avg(Iterable<int?> values) {
      final List<int> valid = values.whereType<int>().toList();
      if (valid.isEmpty) return null;
      return (valid.reduce((int a, int b) => a + b) / valid.length).round();
    }
    String minMax(Iterable<int?> values) {
      final List<int> valid = values.whereType<int>().toList()..sort();
      if (valid.isEmpty) return _notRegistered;
      return '${valid.first} / ${valid.last}';
    }
    final CardioMeasurement last = sorted.first;
    return _keyValueTable(<List<String>>[
      <String>['Cantidad total de registros', measurements.length.toString()],
      <String>['Último registro disponible', _dateTime(last.createdAt)],
      <String>['Promedio sistólica', _value(avg(measurements.map((CardioMeasurement item) => item.averageSystolic)), 'mmHg')],
      <String>['Promedio diastólica', _value(avg(measurements.map((CardioMeasurement item) => item.averageDiastolic)), 'mmHg')],
      <String>['Promedio pulso', _value(avg(measurements.map((CardioMeasurement item) => item.averageHeartRate)), 'bpm')],
      <String>['Mín/Máx sistólica', minMax(measurements.map((CardioMeasurement item) => item.averageSystolic))],
      <String>['Mín/Máx diastólica', minMax(measurements.map((CardioMeasurement item) => item.averageDiastolic))],
      <String>['Mín/Máx pulso', minMax(measurements.map((CardioMeasurement item) => item.averageHeartRate))],
      <String>['Última categoría presión', _bp(last.bloodPressureCategory)],
      <String>['Última categoría pulso', _hr(last.heartRateCategory)],
      <String>['Último estado cardiovascular', _cardioStatus(last.cardiovascularStatus)],
    ]);
  }

  pw.Widget _cardioTable(List<CardioMeasurement> measurements) {
    if (measurements.isEmpty) return pw.Text('Sin registros disponibles');
    final List<CardioMeasurement> sorted = measurements.toList()..sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt));
    final List<List<String>> vitalRows = sorted.map((CardioMeasurement item) => <String>[
      _date(item.createdAt),
      _time(item.createdAt),
      item.averageSystolic == null || item.averageDiastolic == null ? _notRegistered : '${item.averageSystolic}/${item.averageDiastolic}',
      item.averageHeartRate?.toString() ?? _notRegistered,
      _bp(item.bloodPressureCategory),
      _hr(item.heartRateCategory),
      _cardioStatus(item.cardiovascularStatus),
    ]).toList();
    final List<List<String>> contextRows = sorted.map((CardioMeasurement item) => <String>[
      '${_date(item.createdAt)} ${_time(item.createdAt)}',
      _source(item.source),
      _empty(item.notes),
    ]).toList();
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
      pw.TableHelper.fromTextArray(
        headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#EAF2FF')),
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
        cellStyle: const pw.TextStyle(fontSize: 7),
        cellAlignment: pw.Alignment.centerLeft,
        headers: <String>['Fecha', 'Hora', 'Presión', 'Pulso', 'Cat. presión', 'Cat. pulso', 'Estado'],
        data: vitalRows,
      ),
      pw.SizedBox(height: 8),
      pw.TableHelper.fromTextArray(
        headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F4F7FB')),
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
        cellStyle: const pw.TextStyle(fontSize: 7),
        cellAlignment: pw.Alignment.centerLeft,
        columnWidths: <int, pw.TableColumnWidth>{0: const pw.FlexColumnWidth(1), 1: const pw.FlexColumnWidth(1), 2: const pw.FlexColumnWidth(3)},
        headers: <String>['Registro', 'Fuente', 'Notas'],
        data: contextRows,
      ),
    ]);
  }

  pw.Widget _fastSummary(List<FastFinalHistoryRecord> finals) {
    if (finals.isEmpty) return pw.Text('Sin pruebas FAST registradas');
    final List<FastFinalHistoryRecord> sorted = finals.toList()..sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => b.createdAt.compareTo(a.createdAt));
    final FastFinalHistoryRecord last = sorted.first;
    return _keyValueTable(<List<String>>[
      <String>['Cantidad de pruebas FAST finales registradas', finals.length.toString()],
      <String>['Fecha y hora del último resultado', _dateTime(last.createdAt)],
      <String>['Puntaje final', '${last.finalScore.toStringAsFixed(0)}%'],
      <String>['Categoría', _category(last.category)],
      <String>['Módulos alterados', last.alteredModules.isEmpty ? 'Ninguno' : last.alteredModules.join(', ')],
      <String>['Módulos omitidos', last.omittedModules.isEmpty ? 'Ninguno' : last.omittedModules.join(', ')],
      <String>['Acción de alerta', _alertAction(last.alertAction)],
      <String>['Contexto cardiovascular asociado', _yesNo(last.hasCardioContext)],
    ]);
  }

  pw.Widget _fastDetails(List<FastSessionReport> sessions) {
    if (sessions.isEmpty) return pw.Text('Sin pruebas FAST registradas');
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: sessions.map((FastSessionReport session) {
        final FastFinalHistoryRecord? finalRecord = session.finalRecord;
        return pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 10),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey300), borderRadius: pw.BorderRadius.circular(6)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
            pw.Text('${_date(session.startedAt)} ${_time(session.startedAt)}${session.isEstimated ? ' · agrupación estimada' : ''}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            pw.Text(finalRecord == null ? 'Resultado final: No registrado' : 'Resultado final: ${finalRecord.finalScore.toStringAsFixed(0)}% · ${_category(finalRecord.category)}'),
            if (finalRecord != null) pw.Text('Omitidos: ${finalRecord.omittedModules.isEmpty ? 'Ninguno' : finalRecord.omittedModules.join(', ')}'),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F4F7FB')),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headers: <String>['Módulo', 'Estado', 'Visual', 'Interno', 'Riesgo', 'Calidad', 'Omitido'],
              data: FastModule.values.map((FastModule module) {
                final FastHistoryRecord? record = session.recordFor(module);
                return <String>[
                  _module(module),
                  record == null ? _notRegistered : (record.skipped ? 'Omitido' : _visual(record.visualStatus)),
                  record == null || record.skipped ? 'Omitido' : record.score.toStringAsFixed(0),
                  record?.internalScore == null || (record?.skipped ?? false) ? _notRegistered : record!.internalScore!.toStringAsFixed(0),
                  record?.riskScore == null || (record?.skipped ?? false) ? _notRegistered : record!.riskScore!.toStringAsFixed(0),
                  record == null ? _notRegistered : _empty(record.qualityStatus),
                  record == null ? _notRegistered : _yesNo(record.skipped),
                ];
              }).toList(),
            ),
          ]),
        );
      }).toList(),
    );
  }

  pw.Widget _medicalNote() => pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(color: PdfColor.fromHex('#FFF8E1'), borderRadius: pw.BorderRadius.circular(8)),
        child: pw.Text(
          'Este informe es de apoyo informativo y no reemplaza una evaluación médica profesional. Los resultados de la aplicación no constituyen un diagnóstico. Ante sospecha de Accidente Cerebrovascular, síntomas súbitos o empeoramiento del estado de salud, se recomienda acudir inmediatamente a un servicio de urgencias o contactar emergencias.',
          style: const pw.TextStyle(fontSize: 10),
        ),
      );

  pw.Widget _keyValueTable(List<List<String>> rows) => pw.TableHelper.fromTextArray(
        cellAlignment: pw.Alignment.centerLeft,
        headerCount: 0,
        cellStyle: const pw.TextStyle(fontSize: 9),
        columnWidths: <int, pw.TableColumnWidth>{0: const pw.FlexColumnWidth(1.2), 1: const pw.FlexColumnWidth(2)},
        data: rows,
      );

  static const String _notRegistered = 'No registrado';
  String _empty(String? value) => value == null || value.trim().isEmpty ? _notRegistered : value.trim();
  String _value(int? value, String unit) => value == null ? _notRegistered : '$value $unit';
  String _yesNo(bool? value) => value == null ? _notRegistered : (value ? 'Sí' : 'No');
  String _date(DateTime value) => '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
  String _time(DateTime value) => '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  String _dateTime(DateTime value) => '${_date(value)} ${_time(value)}';

  int? _ageFromBirthDate(DateTime? birthDate) {
    if (birthDate == null) return null;
    final DateTime now = DateTime.now();
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) age--;
    return age < 0 ? null : age;
  }

  String _sex(BiologicalSex? value) => switch (value) { BiologicalSex.female => 'Femenino', BiologicalSex.male => 'Masculino', BiologicalSex.other => 'Otro', null => _notRegistered };
  String _activity(PhysicalActivityLevel? value) => switch (value) { PhysicalActivityLevel.low => 'Baja', PhysicalActivityLevel.medium => 'Media', PhysicalActivityLevel.high => 'Alta', null => _notRegistered };
  String _diet(DietQuality? value) => switch (value) { DietQuality.healthy => 'Saludable', DietQuality.intermediate => 'Intermedia', DietQuality.poor => 'Deficiente', null => _notRegistered };
  String _emergencyContacts(UserProfile? profile) => profile == null || profile.emergencyContacts.isEmpty ? _notRegistered : profile.emergencyContacts.map((EmergencyContact contact) => '${contact.name} (${contact.phoneNumber})').join('; ');
  String _bp(BloodPressureCategory value) => switch (value) { BloodPressureCategory.notRecorded => 'No registrada', BloodPressureCategory.normal => 'Normal', BloodPressureCategory.elevated => 'Elevada', BloodPressureCategory.stage1 => 'Etapa 1', BloodPressureCategory.stage2 => 'Etapa 2', BloodPressureCategory.severe => 'Severa' };
  String _hr(HeartRateCategory value) => switch (value) { HeartRateCategory.notRecorded => 'No registrado', HeartRateCategory.normal => 'Normal', HeartRateCategory.low => 'Bajo', HeartRateCategory.high => 'Alto', HeartRateCategory.veryLow => 'Muy bajo', HeartRateCategory.veryHigh => 'Muy alto' };
  String _cardioStatus(CardiovascularStatus value) => switch (value) { CardiovascularStatus.notRecorded => 'No registrado', CardiovascularStatus.normal => 'Normal', CardiovascularStatus.suspicion => 'Sospecha', CardiovascularStatus.highRisk => 'Alto riesgo' };
  String _source(String value) => switch (value) { 'upper_arm_cuff' => 'Brazalete de brazo', 'wrist_cuff' => 'Muñeca', 'other' => 'Otro', _ => 'No especificado' };
  String _category(String value) => switch (value) { 'result_high' => 'Alto', 'result_medium' => 'Medio', 'result_low' => 'Bajo', _ => value };
  String _alertAction(String? value) => switch (value) { null => _notRegistered, 'not_sent_no_fast_alerts' => 'No enviada: sin módulos alterados', 'automatic_fast_alert' => 'Alerta automática', 'prompt_required' => 'Requiere confirmación', 'prompt_sent' => 'Enviada por usuario', 'prompt_declined' => 'Rechazada por usuario', 'failed_no_emergency_contact' => 'Falló: sin contacto válido', _ => value };
  String _module(FastModule module) => switch (module) { FastModule.face => 'Face', FastModule.arm => 'Arm', FastModule.speech => 'Speech' };
  String _visual(FastVisualStatus? status) => switch (status) { FastVisualStatus.none => 'Sin datos', FastVisualStatus.healthy => 'Normal', FastVisualStatus.suspicion => 'Sospecha', FastVisualStatus.highRisk => 'Alto riesgo', null => _notRegistered };
}
