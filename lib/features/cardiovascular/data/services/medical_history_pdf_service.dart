import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../core/utils/fast_visual_preferences.dart';
import '../../../user_profile/domain/entities/user_profile.dart';
import '../../domain/entities/cardio_models.dart';

class MedicalHistoryPdfService {
  const MedicalHistoryPdfService();

  Future<void> shareHistoryPdf({
    required List<CardioMeasurement> cardioHistory,
    required List<FastHistoryRecord> fastHistory,
    required List<FastFinalHistoryRecord> finalFastHistory,
    UserProfile? profile,
  }) async {
    final Uint8List bytes = await buildPdf(
      cardioHistory: cardioHistory,
      fastHistory: fastHistory,
      finalFastHistory: finalFastHistory,
      profile: profile,
    );
    await Printing.sharePdf(bytes: bytes, filename: 'informe_fast_signos_vitales.pdf');
  }

  Future<Uint8List> buildPdf({
    required List<CardioMeasurement> cardioHistory,
    required List<FastHistoryRecord> fastHistory,
    required List<FastFinalHistoryRecord> finalFastHistory,
    UserProfile? profile,
  }) async {
    final pw.Document document = pw.Document();
    final DateTime generatedAt = DateTime.now();
    final List<CardioMeasurement> cardio = List<CardioMeasurement>.from(cardioHistory)..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final List<FastHistoryRecord> fast = List<FastHistoryRecord>.from(fastHistory)..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final List<FastFinalHistoryRecord> finalFast = List<FastFinalHistoryRecord>.from(finalFastHistory)..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (pw.Context context) => <pw.Widget>[
          _header(generatedAt, profile),
          _sectionTitle('Resumen rápido para el médico', PdfColors.blue800),
          _summaryTable(cardio, fast, finalFast, profile),
          _sectionTitle('Historial de presión arterial', PdfColors.blue800),
          _table(<String>['Fecha', 'Hora', 'Sistólica', 'Diastólica', 'Clasificación', 'Observaciones', 'Método'], cardio.map((CardioMeasurement item) => <String>[
                _date(item.createdAt),
                _time(item.createdAt),
                _value(item.averageSystolic),
                _value(item.averageDiastolic),
                _bpCategory(item.bloodPressureCategory),
                _text(item.notes),
                _source(item.source),
              ]).toList()),
          _sectionTitle('Historial de pulso cardiaco', PdfColors.blue800),
          _table(<String>['Fecha', 'Hora', 'Pulso lpm', 'Clasificación', 'Observaciones', 'Método'], cardio.map((CardioMeasurement item) => <String>[
                _date(item.createdAt),
                _time(item.createdAt),
                _value(item.averageHeartRate),
                _hrCategory(item.heartRateCategory),
                _text(item.notes),
                _source(item.source),
              ]).toList()),
          _sectionTitle('Historial de test FAST', PdfColors.blue800),
          _fastTable(fast, finalFast),
          _sectionTitle('Observaciones clínicas o del usuario', PdfColors.blue800),
          _observations(cardio, fast, finalFast, profile),
          pw.SizedBox(height: 12),
          pw.Text('Este informe no reemplaza una evaluación médica profesional.', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.red800)),
        ],
      ),
    );
    return document.save();
  }

  pw.Widget _header(DateTime generatedAt, UserProfile? profile) => pw.Container(
        padding: const pw.EdgeInsets.all(18),
        decoration: pw.BoxDecoration(color: PdfColors.blue50, borderRadius: pw.BorderRadius.circular(14), border: pw.Border.all(color: PdfColors.blue200)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
          pw.Text('FAST ACV Test', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
          pw.SizedBox(height: 4),
          pw.Text('Informe de seguimiento FAST y signos vitales', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Text('Generado: ${_date(generatedAt)} ${_time(generatedAt)}'),
          pw.Text('Paciente: ${_text(profile?.fullName)} · Edad: ${_value(profile?.age)} · Sexo: ${_sex(profile?.sex)}'),
          pw.Text('Contacto emergencia: ${_text(profile?.emergencyContacts.isNotEmpty == true ? '${profile!.emergencyContacts.first.name} ${profile.emergencyContacts.first.phoneNumber}' : null)}'),
          pw.Text('Observaciones: ${_text(profile?.clinicalObservations)}'),
        ]),
      );

  pw.Widget _sectionTitle(String text, PdfColor color) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
        child: pw.Text(text, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: color)),
      );

  pw.Widget _summaryTable(List<CardioMeasurement> cardio, List<FastHistoryRecord> fast, List<FastFinalHistoryRecord> finalFast, UserProfile? profile) {
    final CardioMeasurement? lastCardio = cardio.isEmpty ? null : cardio.first;
    final FastFinalHistoryRecord? lastFast = finalFast.isEmpty ? null : finalFast.first;
    final DateTime? lastDate = <DateTime?>[lastCardio?.createdAt, fast.isEmpty ? null : fast.first.createdAt, lastFast?.createdAt].whereType<DateTime>().fold<DateTime?>(null, (DateTime? previous, DateTime current) => previous == null || current.isAfter(previous) ? current : previous);
    return _table(<String>['Dato', 'Valor'], <List<String>>[
      <String>['Último pulso registrado', lastCardio?.averageHeartRate == null ? _notRegistered : '${lastCardio!.averageHeartRate} lpm'],
      <String>['Última presión arterial registrada', lastCardio?.averageSystolic == null || lastCardio?.averageDiastolic == null ? _notRegistered : '${lastCardio!.averageSystolic}/${lastCardio.averageDiastolic} mmHg'],
      <String>['Último resultado FAST', lastFast == null ? _notRegistered : '${lastFast.finalScore.toStringAsFixed(0)}% · ${_category(lastFast.category)}'],
      <String>['Nivel de sospecha/riesgo más reciente', lastFast == null ? _notRegistered : _riskLabel(lastFast.finalScore)],
      <String>['Cantidad total de pruebas FAST realizadas', finalFast.length.toString()],
      <String>['Cantidad de registros de presión', cardio.where((CardioMeasurement e) => e.averageSystolic != null && e.averageDiastolic != null).length.toString()],
      <String>['Cantidad de registros de pulso', cardio.where((CardioMeasurement e) => e.averageHeartRate != null).length.toString()],
      <String>['Fecha del último registro', lastDate == null ? _notRegistered : '${_date(lastDate)} ${_time(lastDate)}'],
      <String>['Alertas relevantes detectadas', _alerts(cardio, finalFast)],
      <String>['Observaciones importantes', _text(profile?.clinicalObservations)],
    ]);
  }

  pw.Widget _fastTable(List<FastHistoryRecord> fast, List<FastFinalHistoryRecord> finalFast) {
    final List<List<String>> rows = <List<String>>[];
    for (final FastFinalHistoryRecord finalRecord in finalFast) {
      final List<FastHistoryRecord> close = fast.where((FastHistoryRecord item) => item.createdAt.difference(finalRecord.createdAt).abs() < const Duration(minutes: 3)).toList();
      String module(FastModule module) {
        final Iterable<FastHistoryRecord> matches = close.where((FastHistoryRecord item) => item.module == module);
        final FastHistoryRecord? record = matches.isEmpty ? null : matches.first;
        if (record == null) return _notRegistered;
        if (record.skipped) return 'Omitido';
        return '${_visual(record.visualStatus)} ${record.score.toStringAsFixed(0)}%';
      }
      rows.add(<String>[
        _date(finalRecord.createdAt), _time(finalRecord.createdAt), module(FastModule.face), module(FastModule.arm), module(FastModule.speech), '${finalRecord.finalScore.toStringAsFixed(0)}%', _riskLabel(finalRecord.finalScore), finalRecord.omittedModules.isEmpty ? 'Ninguno' : finalRecord.omittedModules.join(', '), _text(finalRecord.alertAction), 'Face: cámara · Arm: sensores · Speech: micrófono',
      ]);
    }
    if (rows.isEmpty) {
      for (final FastHistoryRecord item in fast) {
        rows.add(<String>[_date(item.createdAt), _time(item.createdAt), item.module == FastModule.face ? '${item.score.toStringAsFixed(0)}%' : _notRegistered, item.module == FastModule.arm ? '${item.score.toStringAsFixed(0)}%' : _notRegistered, item.module == FastModule.speech ? '${item.score.toStringAsFixed(0)}%' : _notRegistered, _notRegistered, _visual(item.visualStatus), item.skipped ? item.module.name : 'Ninguno', _text(item.qualityStatus), _method(item.module)]);
      }
    }
    return _table(<String>['Fecha', 'Hora', 'Face', 'Arm', 'Speech', 'Puntaje final', 'Estado', 'Omitidos', 'Observaciones', 'Método'], rows);
  }

  pw.Widget _observations(List<CardioMeasurement> cardio, List<FastHistoryRecord> fast, List<FastFinalHistoryRecord> finalFast, UserProfile? profile) {
    final List<String> notes = <String>[];
    if ((profile?.clinicalObservations ?? '').trim().isNotEmpty) notes.add(profile!.clinicalObservations!.trim());
    notes.addAll(cardio.map((CardioMeasurement item) => item.notes.trim()).where((String note) => note.isNotEmpty));
    notes.addAll(finalFast.expand((FastFinalHistoryRecord item) => item.omittedModules.map((String module) => 'Módulo omitido: $module')));
    if (cardio.any((CardioMeasurement item) => item.alertLevel == AlertLevel.red || item.alertLevel == AlertLevel.critical) || finalFast.any((FastFinalHistoryRecord item) => item.finalScore >= 70)) {
      notes.add('Se detectaron eventos de alarma o riesgo alto/crítico. Se recomienda seguimiento médico.');
    }
    return pw.Bullet(text: notes.isEmpty ? _notRegistered : notes.join('\n'));
  }

  pw.Widget _table(List<String> headers, List<List<String>> rows) => rows.isEmpty
      ? pw.Container(padding: const pw.EdgeInsets.all(10), decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(8)), child: pw.Text(_notRegistered))
      : pw.TableHelper.fromTextArray(headers: headers, data: rows, headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 8), headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800), cellStyle: const pw.TextStyle(fontSize: 7), cellAlignment: pw.Alignment.centerLeft, cellPadding: const pw.EdgeInsets.all(4), border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.4), oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100));

  static const String _notRegistered = 'No registrado';
  String _text(String? value) => value == null || value.trim().isEmpty ? _notRegistered : value.trim();
  String _value(Object? value) => value == null ? _notRegistered : value.toString();
  String _date(DateTime value) => '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
  String _time(DateTime value) => '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  String _sex(BiologicalSex? sex) => sex == null ? _notRegistered : switch (sex) { BiologicalSex.female => 'Femenino', BiologicalSex.male => 'Masculino', BiologicalSex.other => 'Otro' };
  String _source(String source) => switch (source) { 'upper_arm_cuff' => 'Ingresado por usuario', 'wrist_cuff' => 'Manual', 'huawei_watch' => 'smartwatch Huawei', 'health_kit' => 'Health Kit', 'sensor' => 'sensor externo', 'other' => 'manual', _ => _notRegistered };
  String _bpCategory(BloodPressureCategory c) => switch (c) { BloodPressureCategory.normal => 'Normal', BloodPressureCategory.elevated => 'Elevada', BloodPressureCategory.stage1 => 'Hipertensión etapa 1', BloodPressureCategory.stage2 => 'Hipertensión etapa 2', BloodPressureCategory.severe => 'Severa/crítica', BloodPressureCategory.notRecorded => _notRegistered };
  String _hrCategory(HeartRateCategory c) => switch (c) { HeartRateCategory.normal => 'Normal', HeartRateCategory.low => 'Baja', HeartRateCategory.high => 'Alta', HeartRateCategory.veryLow => 'Muy baja', HeartRateCategory.veryHigh => 'Muy alta', HeartRateCategory.notRecorded => _notRegistered };
  String _visual(FastVisualStatus? s) => switch (s) { FastVisualStatus.healthy => 'Bajo', FastVisualStatus.suspicion => 'Moderado', FastVisualStatus.highRisk => 'Alto/crítico', FastVisualStatus.none || null => _notRegistered };
  String _riskLabel(double score) => score >= 70 ? 'Alto/crítico' : score >= 40 ? 'Moderado' : 'Bajo';
  String _category(String category) => category.replaceAll('_', ' ');
  String _method(FastModule module) => switch (module) { FastModule.face => 'cámara del teléfono', FastModule.arm => 'sensores del teléfono', FastModule.speech => 'micrófono' };
  String _alerts(List<CardioMeasurement> cardio, List<FastFinalHistoryRecord> fast) {
    final int cardioAlerts = cardio.where((CardioMeasurement item) => item.alertLevel == AlertLevel.red || item.alertLevel == AlertLevel.critical).length;
    final int fastAlerts = fast.where((FastFinalHistoryRecord item) => item.finalScore >= 70).length;
    if (cardioAlerts == 0 && fastAlerts == 0) return 'Sin alertas críticas registradas';
    return 'Cardiovasculares: $cardioAlerts · FAST alto/crítico: $fastAlerts';
  }
}
