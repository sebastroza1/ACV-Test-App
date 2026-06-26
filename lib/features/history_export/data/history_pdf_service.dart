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

  static final PdfColor _clinicalBlue = PdfColor.fromHex('#1F5F9F');
  static final PdfColor _deepBlue = PdfColor.fromHex('#143B63');
  static final PdfColor _softBlue = PdfColor.fromHex('#EAF3FB');
  static final PdfColor _softGrey = PdfColor.fromHex('#F5F7FA');
  static final PdfColor _borderGrey = PdfColor.fromHex('#DDE5ED');
  static final PdfColor _textGrey = PdfColor.fromHex('#4B5563');
  static final PdfColor _normalGreen = PdfColor.fromHex('#DFF3E6');
  static final PdfColor _warningAmber = PdfColor.fromHex('#FFF4D8');
  static final PdfColor _alertRed = PdfColor.fromHex('#FDE2E2');

  Future<Uint8List> buildPdf() async {
    final HistoryReportData data = await _builder.build();
    final pw.Document document = pw.Document();
    final DateTime generatedAt = data.generatedAt;

    document.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          margin: const pw.EdgeInsets.fromLTRB(28, 30, 28, 38),
        ),
        footer: (pw.Context context) => _footer(context, generatedAt),
        build: (pw.Context context) => <pw.Widget>[
          _coverHeader(data),
          _sectionCard(title: 'Resumen ejecutivo', child: _executiveSummary(data)),
          _sectionCard(title: 'Datos del usuario', child: _userSection(data.profile)),
          _sectionCard(title: 'Antecedentes, hábitos y contexto clínico', child: _clinicalSection(data.profile)),
          _sectionCard(title: 'Resumen cardiovascular', child: _cardioSummary(data.cardioMeasurements)),
          _sectionCard(title: 'Registros de presión arterial y pulso', child: _cardioTable(data.cardioMeasurements)),
          _sectionCard(title: 'Resumen FAST', child: _fastSummary(data.fastFinalRecords)),
          _sectionCard(title: 'Detalle cronológico FAST', child: _fastDetails(data.fastSessions)),
          _sectionCard(title: 'Observaciones del informe', child: _reportObservations(data)),
          _medicalNote(),
        ],
      ),
    );
    return document.save();
  }

  pw.Widget _coverHeader(HistoryReportData data) {
    final String period = data.firstRecordAt == null || data.lastRecordAt == null
        ? 'Sin registros disponibles'
        : '${_date(data.firstRecordAt!)} - ${_date(data.lastRecordAt!)}';
    return pw.Container(
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: _borderGrey),
      ),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: pw.BoxDecoration(
            color: _clinicalBlue,
            borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(12)),
          ),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
            pw.Text('ACV-Test-App', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 12)),
            pw.SizedBox(height: 5),
            pw.Text(
              'Informe clínico de seguimiento FAST y cardiovascular',
              style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 20),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              'Registro de presión arterial, pulso y evaluación neurológica orientativa',
              style: const pw.TextStyle(color: PdfColors.white, fontSize: 11),
            ),
          ]),
        ),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: _softBlue, borderRadius: pw.BorderRadius.vertical(bottom: pw.Radius.circular(12))),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
            pw.Expanded(
              child: _compactInfo('Generado', _dateTime(data.generatedAt)),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: _compactInfo('Período cubierto', period),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: _compactInfo('Uso', 'Informe informativo y de apoyo clínico'),
            ),
          ]),
        ),
      ]),
    );
  }

  pw.Widget _footer(pw.Context context, DateTime generatedAt) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _borderGrey, width: 0.8))),
      child: pw.Row(children: <pw.Widget>[
        pw.Expanded(child: pw.Text('ACV-Test-App · Informe FAST y cardiovascular', style: pw.TextStyle(fontSize: 8, color: _textGrey))),
        pw.Text('Generado ${_date(generatedAt)} · Página ${context.pageNumber} de ${context.pagesCount}', style: pw.TextStyle(fontSize: 8, color: _textGrey)),
      ]),
    );
  }

  pw.Widget _sectionCard({required String title, required pw.Widget child}) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 14),
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _borderGrey),
      ),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
        pw.Row(children: <pw.Widget>[
          pw.Container(width: 4, height: 18, decoration: pw.BoxDecoration(color: _clinicalBlue, borderRadius: pw.BorderRadius.circular(2))),
          pw.SizedBox(width: 8),
          pw.Text(title, style: pw.TextStyle(color: _deepBlue, fontWeight: pw.FontWeight.bold, fontSize: 14)),
        ]),
        pw.SizedBox(height: 10),
        child,
      ]),
    );
  }

  pw.Widget _executiveSummary(HistoryReportData data) {
    final UserProfile? profile = data.profile;
    final CardioMeasurement? lastCardio = data.cardioMeasurements.isEmpty ? null : (data.cardioMeasurements.toList()..sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt))).first;
    final FastFinalHistoryRecord? lastFast = data.fastFinalRecords.isEmpty ? null : (data.fastFinalRecords.toList()..sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => b.createdAt.compareTo(a.createdAt))).first;
    final List<String> observations = _summaryObservations(data);
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
      pw.Wrap(spacing: 8, runSpacing: 8, children: <pw.Widget>[
        _summaryTile('Usuario', _empty(profile?.fullName), _softBlue),
        _summaryTile('Edad / sexo', '${profile?.age?.toString() ?? _ageFromBirthDate(profile?.birthDate)?.toString() ?? _notRegistered} · ${_sex(profile?.sex)}', _softBlue),
        _summaryTile('Registros cardiovasculares', data.cardioMeasurements.length.toString(), _softGrey),
        _summaryTile('Pruebas FAST', data.fastFinalRecords.length.toString(), _softGrey),
        _summaryTile('Última presión/pulso', lastCardio == null ? _notRegistered : '${_pressure(lastCardio)} · ${_pulse(lastCardio)}', _statusColor(lastCardio?.cardiovascularStatus)),
        _summaryTile('Último FAST', lastFast == null ? _notRegistered : '${lastFast.finalScore.toStringAsFixed(0)}% · ${_category(lastFast.category)}', _fastColor(lastFast?.category)),
      ]),
      if (observations.isNotEmpty) ...<pw.Widget>[
        pw.SizedBox(height: 10),
        _bulletList(observations),
      ],
    ]);
  }

  pw.Widget _userSection(UserProfile? profile) {
    final List<EmergencyContact> contacts = profile?.emergencyContacts ?? const <EmergencyContact>[];
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
      _twoColumnGrid(<List<String>>[
        <String>['Nombre completo', _empty(profile?.fullName)],
        <String>['Edad', profile?.age?.toString() ?? _ageFromBirthDate(profile?.birthDate)?.toString() ?? _notRegistered],
        <String>['Fecha de nacimiento', profile == null ? _notRegistered : _date(profile.birthDate)],
        <String>['Sexo', _sex(profile?.sex)],
        <String>['Teléfono', _empty(profile?.phoneNumber)],
      ]),
      pw.SizedBox(height: 8),
      _subheading('Contactos de emergencia'),
      if (contacts.isEmpty)
        _mutedText(_notRegistered)
      else
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: contacts.map((EmergencyContact contact) => _contactRow(contact)).toList(),
        ),
    ]);
  }

  pw.Widget _clinicalSection(UserProfile? profile) {
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
      _subheading('Antecedentes y enfermedades'),
      _chipGrid(<List<String>>[
        <String>['Hipertensión', _yesNo(profile?.hasHypertension), _yesNoTone(profile?.hasHypertension)],
        <String>['Diabetes', _yesNo(profile?.hasDiabetes), _yesNoTone(profile?.hasDiabetes)],
        <String>['ACV previo', _yesNo(profile?.hasPreviousStroke), _yesNoTone(profile?.hasPreviousStroke)],
        <String>['Enfermedad cardíaca', _yesNo(profile?.hasHeartDisease), _yesNoTone(profile?.hasHeartDisease)],
        <String>['Colesterol alto', _yesNo(profile?.hasHighCholesterol), _yesNoTone(profile?.hasHighCholesterol)],
      ]),
      pw.SizedBox(height: 10),
      _subheading('Hábitos'),
      _twoColumnGrid(<List<String>>[
        <String>['Tabaquismo', _yesNo(profile?.isSmoker)],
        <String>['Consumo de alcohol', _yesNo(profile?.drinksAlcohol)],
        <String>['Actividad física', _activity(profile?.physicalActivityLevel)],
        <String>['Horas de sueño', profile?.sleepHours?.toStringAsFixed(1) ?? _notRegistered],
        <String>['Calidad de dieta', _diet(profile?.dietQuality)],
      ]),
      pw.SizedBox(height: 10),
      _subheading('Medicamentos, alergias y observaciones'),
      _textBox('Medicamentos relevantes', _empty(profile?.relevantMedication)),
      _textBox('Alergias relevantes', _empty(profile?.relevantAllergies)),
      _textBox('Observaciones clínicas', _empty(profile?.clinicalObservations)),
    ]);
  }

  pw.Widget _cardioSummary(List<CardioMeasurement> measurements) {
    if (measurements.isEmpty) return _emptyState('Sin registros cardiovasculares disponibles.');
    final List<CardioMeasurement> sorted = measurements.toList()..sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt));
    final CardioMeasurement last = sorted.first;
    return pw.Wrap(spacing: 8, runSpacing: 8, children: <pw.Widget>[
      _summaryTile('Total registros', measurements.length.toString(), _softGrey),
      _summaryTile('Último registro', _dateTime(last.createdAt), _softBlue),
      _summaryTile('Promedio sistólica', _value(_average(measurements.map((CardioMeasurement item) => item.averageSystolic)), 'mmHg'), _softGrey),
      _summaryTile('Promedio diastólica', _value(_average(measurements.map((CardioMeasurement item) => item.averageDiastolic)), 'mmHg'), _softGrey),
      _summaryTile('Promedio pulso', _value(_average(measurements.map((CardioMeasurement item) => item.averageHeartRate)), 'lpm'), _softGrey),
      _summaryTile('Mín/Máx sistólica', _minMax(measurements.map((CardioMeasurement item) => item.averageSystolic)), _softGrey),
      _summaryTile('Mín/Máx diastólica', _minMax(measurements.map((CardioMeasurement item) => item.averageDiastolic)), _softGrey),
      _summaryTile('Mín/Máx pulso', _minMax(measurements.map((CardioMeasurement item) => item.averageHeartRate)), _softGrey),
      _summaryTile('Última categoría presión', _bp(last.bloodPressureCategory), _bpColor(last.bloodPressureCategory)),
      _summaryTile('Última categoría pulso', _hr(last.heartRateCategory), _hrColor(last.heartRateCategory)),
      _summaryTile('Último estado', _cardioStatus(last.cardiovascularStatus), _statusColor(last.cardiovascularStatus)),
    ]);
  }

  pw.Widget _cardioTable(List<CardioMeasurement> measurements) {
    if (measurements.isEmpty) return _emptyState('Sin registros disponibles.');
    final List<CardioMeasurement> sorted = measurements.toList()..sort((CardioMeasurement a, CardioMeasurement b) => b.createdAt.compareTo(a.createdAt));
    final List<List<String>> vitalRows = sorted.map((CardioMeasurement item) => <String>[
          _date(item.createdAt),
          _time(item.createdAt),
          _pressure(item),
          _pulse(item),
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
      _subheading('Signos vitales'),
      _clinicalTable(
        headers: <String>['Fecha', 'Hora', 'Presión', 'Pulso', 'Cat. presión', 'Cat. pulso', 'Estado'],
        data: vitalRows,
      ),
      pw.SizedBox(height: 10),
      _subheading('Fuente, contexto y notas'),
      _clinicalTable(
        headers: <String>['Registro', 'Fuente', 'Notas'],
        data: contextRows,
        columnWidths: <int, pw.TableColumnWidth>{0: const pw.FlexColumnWidth(1.1), 1: const pw.FlexColumnWidth(1), 2: const pw.FlexColumnWidth(3.2)},
      ),
    ]);
  }

  pw.Widget _fastSummary(List<FastFinalHistoryRecord> finals) {
    if (finals.isEmpty) return _emptyState('Sin pruebas FAST registradas.');
    final List<FastFinalHistoryRecord> sorted = finals.toList()..sort((FastFinalHistoryRecord a, FastFinalHistoryRecord b) => b.createdAt.compareTo(a.createdAt));
    final FastFinalHistoryRecord last = sorted.first;
    return pw.Wrap(spacing: 8, runSpacing: 8, children: <pw.Widget>[
      _summaryTile('Evaluaciones registradas', finals.length.toString(), _softGrey),
      _summaryTile('Último resultado', '${last.finalScore.toStringAsFixed(0)}% · ${_category(last.category)}', _fastColor(last.category)),
      _summaryTile('Fecha último FAST', _dateTime(last.createdAt), _softBlue),
      _summaryTile('Módulos alterados', last.alteredModules.isEmpty ? 'Ninguno' : last.alteredModules.join(', '), last.alteredModules.isEmpty ? _normalGreen : _warningAmber),
      _summaryTile('Módulos omitidos', last.omittedModules.isEmpty ? 'Ninguno' : last.omittedModules.join(', '), last.omittedModules.isEmpty ? _normalGreen : _warningAmber),
      _summaryTile('Acción de alerta', _alertAction(last.alertAction), _softGrey),
      _summaryTile('Contexto cardiovascular', _yesNo(last.hasCardioContext), _softGrey),
    ]);
  }

  pw.Widget _fastDetails(List<FastSessionReport> sessions) {
    if (sessions.isEmpty) return _emptyState('Sin pruebas FAST registradas.');
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: sessions.map((FastSessionReport session) => _fastSessionCard(session)).toList(),
    );
  }

  pw.Widget _fastSessionCard(FastSessionReport session) {
    final FastFinalHistoryRecord? finalRecord = session.finalRecord;
    final PdfColor tone = _fastColor(finalRecord?.category);
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(9),
        border: pw.Border.all(color: _borderGrey),
      ),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: pw.BoxDecoration(color: tone, borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(9))),
          child: pw.Row(children: <pw.Widget>[
            pw.Expanded(
              child: pw.Text(
                'Sesión FAST · ${_date(session.startedAt)} ${_time(session.startedAt)}${session.isEstimated ? ' · agrupación estimada' : ''}',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _deepBlue, fontSize: 10),
              ),
            ),
            pw.Text(finalRecord == null ? 'Resultado final no registrado' : '${finalRecord.finalScore.toStringAsFixed(0)}% · ${_category(finalRecord.category)}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
          ]),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(10),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
            if (finalRecord != null)
              pw.Text('Módulos omitidos: ${finalRecord.omittedModules.isEmpty ? 'Ninguno' : finalRecord.omittedModules.join(', ')}', style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 6),
            _clinicalTable(
              headers: <String>['Módulo', 'Estado', 'Visual', 'Interno', 'Riesgo', 'Calidad', 'Omitido'],
              data: FastModule.values.map((FastModule module) {
                final FastHistoryRecord? record = session.recordFor(module);
                return <String>[
                  _module(module),
                  record == null ? _notRegistered : (record.skipped ? 'Omitido' : _visual(record.visualStatus)),
                  record == null || record.skipped ? 'Omitido' : '${record.score.toStringAsFixed(0)}%',
                  record?.internalScore == null || (record?.skipped ?? false) ? _notRegistered : '${record!.internalScore!.toStringAsFixed(0)}%',
                  record?.riskScore == null || (record?.skipped ?? false) ? _notRegistered : '${record!.riskScore!.toStringAsFixed(0)}%',
                  record == null ? _notRegistered : _empty(record.qualityStatus),
                  record == null ? _notRegistered : _yesNo(record.skipped),
                ];
              }).toList(),
            ),
          ]),
        ),
      ]),
    );
  }

  pw.Widget _reportObservations(HistoryReportData data) {
    final List<String> observations = _summaryObservations(data);
    if (data.profile == null) observations.add('No hay perfil de usuario registrado en la app.');
    if (data.cardioMeasurements.isEmpty) observations.add('El historial cardiovascular está vacío.');
    if (data.fastFinalRecords.isEmpty && data.fastModuleRecords.isEmpty) observations.add('No hay evaluaciones FAST registradas.');
    if (data.profile != null && _hasMissingClinicalInfo(data.profile!)) observations.add('Existe información clínica del perfil que no está registrada o está incompleta.');
    return observations.isEmpty ? _emptyState('No se identifican observaciones adicionales a partir de los datos guardados.') : _bulletList(observations.toSet().toList());
  }

  pw.Widget _medicalNote() => pw.Container(
        margin: const pw.EdgeInsets.only(top: 14),
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: _warningAmber,
          borderRadius: pw.BorderRadius.circular(10),
          border: pw.Border.all(color: PdfColor.fromHex('#E7C76E')),
        ),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
          pw.Text('!', style: pw.TextStyle(color: _deepBlue, fontWeight: pw.FontWeight.bold, fontSize: 18)),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
              pw.Text('Nota médica aclaratoria', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _deepBlue, fontSize: 11)),
              pw.SizedBox(height: 4),
              pw.Text(
                'Este informe es de apoyo informativo y no reemplaza una evaluación médica profesional. Los resultados de la aplicación no constituyen un diagnóstico. Ante sospecha de Accidente Cerebrovascular, síntomas súbitos o empeoramiento del estado de salud, se recomienda acudir inmediatamente a un servicio de urgencias o contactar emergencias.',
                style: const pw.TextStyle(fontSize: 9, lineSpacing: 2),
              ),
            ]),
          ),
        ]),
      );

  pw.Widget _clinicalTable({required List<String> headers, required List<List<String>> data, Map<int, pw.TableColumnWidth>? columnWidths}) {
    return pw.TableHelper.fromTextArray(
      border: pw.TableBorder.all(color: _borderGrey, width: 0.5),
      headerDecoration: pw.BoxDecoration(color: _softBlue),
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _deepBlue, fontSize: 8),
      cellStyle: pw.TextStyle(color: PdfColors.black, fontSize: 7.4),
      cellAlignment: pw.Alignment.centerLeft,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#FBFCFE')),
      columnWidths: columnWidths,
      headers: headers,
      data: data,
    );
  }

  pw.Widget _twoColumnGrid(List<List<String>> rows) {
    return pw.Wrap(
      spacing: 8,
      runSpacing: 8,
      children: rows.map((List<String> row) => _infoBox(row.first, row.length > 1 ? row[1] : _notRegistered)).toList(),
    );
  }

  pw.Widget _chipGrid(List<List<String>> rows) {
    return pw.Wrap(
      spacing: 7,
      runSpacing: 7,
      children: rows.map((List<String> row) {
        final PdfColor color = row.length > 2 ? _toneColor(row[2]) : _softGrey;
        return _summaryTile(row[0], row[1], color, width: 118, minHeight: 42);
      }).toList(),
    );
  }

  pw.Widget _summaryTile(String label, String value, PdfColor color, {double width = 150, double minHeight = 54}) {
    return pw.Container(
      width: width,
      constraints: pw.BoxConstraints(minHeight: minHeight),
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(color: color, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: _borderGrey, width: 0.5)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, mainAxisAlignment: pw.MainAxisAlignment.center, children: <pw.Widget>[
        pw.Text(label, style: pw.TextStyle(color: _textGrey, fontSize: 7.5, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 3),
        pw.Text(value, style: pw.TextStyle(color: PdfColors.black, fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
      ]),
    );
  }

  pw.Widget _infoBox(String label, String value) {
    return pw.Container(
      width: 250,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(color: _softGrey, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: _borderGrey, width: 0.5)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
        pw.Text(label, style: pw.TextStyle(color: _textGrey, fontSize: 8, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 3),
        pw.Text(value, style: const pw.TextStyle(fontSize: 9.5)),
      ]),
    );
  }

  pw.Widget _compactInfo(String label, String value) {
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
      pw.Text(label, style: pw.TextStyle(color: _textGrey, fontWeight: pw.FontWeight.bold, fontSize: 8)),
      pw.SizedBox(height: 2),
      pw.Text(value, style: pw.TextStyle(color: _deepBlue, fontWeight: pw.FontWeight.bold, fontSize: 9)),
    ]);
  }

  pw.Widget _subheading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 5),
        child: pw.Text(text, style: pw.TextStyle(color: _deepBlue, fontWeight: pw.FontWeight.bold, fontSize: 10)),
      );

  pw.Widget _textBox(String label, String value) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 6),
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(color: _softGrey, borderRadius: pw.BorderRadius.circular(7), border: pw.Border.all(color: _borderGrey, width: 0.5)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
        pw.Text(label, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _textGrey, fontSize: 8)),
        pw.SizedBox(height: 3),
        pw.Text(value, style: const pw.TextStyle(fontSize: 9, lineSpacing: 2)),
      ]),
    );
  }

  pw.Widget _contactRow(EmergencyContact contact) {
    final String relation = _empty(contact.relationship) == _notRegistered ? '' : ' · ${contact.relationship}';
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 4),
      padding: const pw.EdgeInsets.all(7),
      decoration: pw.BoxDecoration(color: _softGrey, borderRadius: pw.BorderRadius.circular(7)),
      child: pw.Text('${_empty(contact.name)} · ${_empty(contact.phoneNumber)}$relation', style: const pw.TextStyle(fontSize: 9)),
    );
  }

  pw.Widget _bulletList(List<String> items) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: items.map((String item) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: <pw.Widget>[
          pw.Text('• ', style: pw.TextStyle(color: _clinicalBlue, fontWeight: pw.FontWeight.bold)),
          pw.Expanded(child: pw.Text(item, style: const pw.TextStyle(fontSize: 9, lineSpacing: 2))),
        ]),
      )).toList(),
    );
  }

  pw.Widget _mutedText(String text) => pw.Text(text, style: pw.TextStyle(color: _textGrey, fontSize: 9));

  pw.Widget _emptyState(String text) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(color: _softGrey, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: _borderGrey, width: 0.5)),
      child: pw.Text(text, style: pw.TextStyle(color: _textGrey, fontSize: 9)),
    );
  }

  List<String> _summaryObservations(HistoryReportData data) {
    final List<String> observations = <String>[];
    if (data.cardioMeasurements.isEmpty) {
      observations.add('Sin registros cardiovasculares disponibles.');
    } else if (data.cardioMeasurements.any((CardioMeasurement item) => item.cardiovascularStatus == CardiovascularStatus.suspicion || item.cardiovascularStatus == CardiovascularStatus.highRisk)) {
      observations.add('Existen registros cardiovasculares con sospecha o alto riesgo guardados por la app.');
    } else {
      observations.add('Predominan registros cardiovasculares sin alerta en los datos guardados.');
    }
    if (data.fastFinalRecords.any((FastFinalHistoryRecord item) => item.category == 'result_high' || item.category == 'result_medium')) {
      observations.add('Se registran evaluaciones FAST con categoría de sospecha guardada por la app.');
    }
    if (data.fastFinalRecords.any((FastFinalHistoryRecord item) => item.omittedModules.isNotEmpty) || data.fastModuleRecords.any((FastHistoryRecord item) => item.skipped)) {
      observations.add('Hay módulos omitidos o inconclusos en una o más evaluaciones FAST.');
    }
    if (data.fastSessions.any((FastSessionReport item) => item.isEstimated)) {
      observations.add('Algunos registros FAST antiguos se agruparon por cercanía temporal porque no tienen identificador de sesión.');
    }
    return observations;
  }

  bool _hasMissingClinicalInfo(UserProfile profile) {
    return (profile.relevantMedication == null || profile.relevantMedication!.trim().isEmpty) ||
        (profile.relevantAllergies == null || profile.relevantAllergies!.trim().isEmpty) ||
        (profile.clinicalObservations == null || profile.clinicalObservations!.trim().isEmpty);
  }

  int? _average(Iterable<int?> values) {
    final List<int> valid = values.whereType<int>().toList();
    if (valid.isEmpty) return null;
    return (valid.reduce((int a, int b) => a + b) / valid.length).round();
  }

  String _minMax(Iterable<int?> values) {
    final List<int> valid = values.whereType<int>().toList()..sort();
    if (valid.isEmpty) return _notRegistered;
    return '${valid.first} / ${valid.last}';
  }

  static const String _notRegistered = 'No registrado';
  String _empty(String? value) => value == null || value.trim().isEmpty ? _notRegistered : value.trim();
  String _value(int? value, String unit) => value == null ? _notRegistered : '$value $unit';
  String _yesNo(bool? value) => value == null ? _notRegistered : (value ? 'Sí' : 'No');
  String _date(DateTime value) => '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
  String _time(DateTime value) => '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  String _dateTime(DateTime value) => '${_date(value)} ${_time(value)}';
  String _pressure(CardioMeasurement item) => item.averageSystolic == null || item.averageDiastolic == null ? _notRegistered : '${item.averageSystolic}/${item.averageDiastolic} mmHg';
  String _pulse(CardioMeasurement item) => item.averageHeartRate == null ? _notRegistered : '${item.averageHeartRate} lpm';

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
  String _bp(BloodPressureCategory value) => switch (value) { BloodPressureCategory.notRecorded => 'No registrada', BloodPressureCategory.normal => 'Normal', BloodPressureCategory.elevated => 'Elevada', BloodPressureCategory.stage1 => 'Etapa 1', BloodPressureCategory.stage2 => 'Etapa 2', BloodPressureCategory.severe => 'Severa' };
  String _hr(HeartRateCategory value) => switch (value) { HeartRateCategory.notRecorded => 'No registrado', HeartRateCategory.normal => 'Normal', HeartRateCategory.low => 'Bajo', HeartRateCategory.high => 'Alto', HeartRateCategory.veryLow => 'Muy bajo', HeartRateCategory.veryHigh => 'Muy alto' };
  String _cardioStatus(CardiovascularStatus value) => switch (value) { CardiovascularStatus.notRecorded => 'No registrado', CardiovascularStatus.normal => 'Normal', CardiovascularStatus.suspicion => 'Sospecha', CardiovascularStatus.highRisk => 'Alto riesgo' };
  String _source(String value) => switch (value) { 'upper_arm_cuff' => 'Brazalete de brazo', 'wrist_cuff' => 'Muñeca', 'other' => 'Otro', _ => 'No especificado' };
  String _category(String value) => switch (value) { 'result_high' => 'Alto', 'result_medium' => 'Medio', 'result_low' => 'Bajo', _ => value };
  String _alertAction(String? value) => switch (value) { null => _notRegistered, 'not_sent_no_fast_alerts' => 'No enviada: sin módulos alterados', 'automatic_fast_alert' => 'Alerta automática', 'prompt_required' => 'Requiere confirmación', 'prompt_sent' => 'Enviada por usuario', 'prompt_declined' => 'Rechazada por usuario', 'failed_no_emergency_contact' => 'Falló: sin contacto válido', _ => value };
  String _module(FastModule module) => switch (module) { FastModule.face => 'Face', FastModule.arm => 'Arm', FastModule.speech => 'Speech' };
  String _visual(FastVisualStatus? status) => switch (status) { FastVisualStatus.none => 'Sin datos', FastVisualStatus.healthy => 'Normal', FastVisualStatus.suspicion => 'Sospecha', FastVisualStatus.highRisk => 'Alto riesgo', null => _notRegistered };
  String _yesNoTone(bool? value) => value == true ? 'warning' : 'normal';

  PdfColor _toneColor(String tone) => switch (tone) { 'warning' => _warningAmber, 'alert' => _alertRed, 'normal' => _normalGreen, _ => _softGrey };
  PdfColor _bpColor(BloodPressureCategory value) => switch (value) { BloodPressureCategory.normal => _normalGreen, BloodPressureCategory.elevated || BloodPressureCategory.stage1 => _warningAmber, BloodPressureCategory.stage2 || BloodPressureCategory.severe => _alertRed, BloodPressureCategory.notRecorded => _softGrey };
  PdfColor _hrColor(HeartRateCategory value) => switch (value) { HeartRateCategory.normal => _normalGreen, HeartRateCategory.low || HeartRateCategory.high => _warningAmber, HeartRateCategory.veryLow || HeartRateCategory.veryHigh => _alertRed, HeartRateCategory.notRecorded => _softGrey };
  PdfColor _statusColor(CardiovascularStatus? value) => switch (value) { CardiovascularStatus.normal => _normalGreen, CardiovascularStatus.suspicion => _warningAmber, CardiovascularStatus.highRisk => _alertRed, CardiovascularStatus.notRecorded || null => _softGrey };
  PdfColor _fastColor(String? category) => switch (category) { 'result_low' => _normalGreen, 'result_medium' => _warningAmber, 'result_high' => _alertRed, _ => _softGrey };
}
