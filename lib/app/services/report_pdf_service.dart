import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../core/utils/date_time_utils.dart';
import '../data/enums/practice_enums.dart';
import '../modules/profile/models/profile_model.dart';
import '../modules/review_feedback/controllers/review_feedback_controller.dart';

/// Offline PDF report generator and share helper for DuTalk evaluations.
///
/// Works identically across Windows, Linux, and macOS without network access.
class ReportPdfService {
  ReportPdfService._();

  static const PdfColor _brandDark = PdfColor.fromInt(0xFF1E2433);
  static const PdfColor _brandAccent = PdfColor.fromInt(0xFF242936);
  static const PdfColor _textPrimary = PdfColor.fromInt(0xFF1E2433);
  static const PdfColor _textSecondary = PdfColor.fromInt(0xFF475569);
  static const PdfColor _textMuted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _borderColor = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _cardBg = PdfColor.fromInt(0xFFF8FAFC);
  static const PdfColor _trackBg = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _strongColor = PdfColor.fromInt(0xFF16A34A);
  static const PdfColor _goodColor = PdfColor.fromInt(0xFF2563EB);
  static const PdfColor _warnColor = PdfColor.fromInt(0xFFD97706);
  static const PdfColor _errorColor = PdfColor.fromInt(0xFFDC2626);

  static String? cleanProfileValue(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    const placeholders = {
      'student user',
      'not specified',
      'not set',
      '-',
      'n/a',
    };
    if (placeholders.contains(trimmed.toLowerCase())) {
      return null;
    }
    return trimmed;
  }

  static Future<Uint8List?> _loadLogoBytes() async {
    try {
      final data = await rootBundle.load('assets/app_logo/logo.png');
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  static PdfColor _colorForScore(int score) {
    if (score <= 0) return _textMuted;
    if (score >= 80) return _strongColor;
    if (score >= 65) return _goodColor;
    if (score >= 50) return _warnColor;
    return _errorColor;
  }

  /// Generates the complete Interview / English Conversation PDF report bytes.
  static Future<Uint8List> buildReportPdfBytes({
    required ProfileModel profile,
    required PracticeModule module,
    required String sessionTitle,
    required int overallScore,
    required String overallGrade,
    required String performanceSummary,
    required String durationText,
    required List<FeedbackMetric> metrics,
    required List<String> keyStrengths,
    required List<String> areasToImprove,
    required List<String> improvementTips,
    DateTime? generatedAt,
    Uint8List? logoBytesOverride,
  }) async {
    final now = generatedAt ?? DateTime.now();
    final logoBytes = logoBytesOverride ?? await _loadLogoBytes();
    final logoImage = logoBytes != null ? pw.MemoryImage(logoBytes) : null;

    final fullName = cleanProfileValue(profile.fullName) ?? 'Not provided';
    final programme = cleanProfileValue(profile.programme) ?? 'Not provided';
    final semester = cleanProfileValue(profile.semester) ?? 'Not provided';
    final batch = cleanProfileValue(profile.batch) ?? 'Not provided';
    final enrollmentNo =
        cleanProfileValue(profile.enrollmentNo) ?? 'Not provided';
    final rollNo = cleanProfileValue(profile.rollNo) ?? 'Not provided';
    final email = cleanProfileValue(profile.email);
    final phone = cleanProfileValue(profile.phoneNumber);

    final generatedLabel =
        '${DateTimeUtils.formatDate(now)} at ${DateTimeUtils.formatTime(now)}';
    final safeTitle =
        sessionTitle.trim().isNotEmpty ? sessionTitle.trim() : module.title;
    final safeGrade =
        overallGrade.trim().isNotEmpty ? overallGrade.trim() : 'Evaluated';
    final safeDuration =
        durationText.trim().isNotEmpty ? durationText.trim() : '0m 0s';
    final scoreColor = _colorForScore(overallScore);

    final pdf = pw.Document(
      title: 'DuTalk Performance Report - $safeTitle',
      author: 'DuTalk',
      creator: 'DuTalk Desktop',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 42),
        footer: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: _borderColor, width: 0.75),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'DuTalk | AI Interview & English Practice Coach',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: _textMuted,
                ),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: _textMuted,
                ),
              ),
            ],
          ),
        ),
        build: (context) => [
          // 1. Header — DuTalk logo & report title
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: _brandDark,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Row(
                  children: [
                    if (logoImage != null) ...[
                      pw.Container(
                        width: 34,
                        height: 34,
                        padding: const pw.EdgeInsets.all(2),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.white,
                          borderRadius: pw.BorderRadius.circular(4),
                        ),
                        child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                      ),
                      pw.SizedBox(width: 12),
                    ],
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'DuTalk',
                          style: pw.TextStyle(
                            fontSize: 16,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Interview Performance Report',
                          style: const pw.TextStyle(
                            fontSize: 11,
                            color: PdfColor.fromInt(0xFFD4D4D8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Generated',
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        color: PdfColor.fromInt(0xFF94A3B8),
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      generatedLabel,
                      style: pw.TextStyle(
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // 2. Student Profile
          _buildSectionTitle('Student Profile'),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: _cardBg,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.75),
            ),
            child: pw.Column(
              children: [
                _buildInfoRow(
                  'Full Name',
                  fullName,
                  'Programme / Department',
                  programme,
                ),
                pw.SizedBox(height: 10),
                _buildInfoRow(
                  'Semester',
                  semester,
                  'Batch',
                  batch,
                ),
                pw.SizedBox(height: 10),
                _buildInfoRow(
                  'Enrollment Number',
                  enrollmentNo,
                  'Roll Number',
                  rollNo,
                ),
                if (email != null || phone != null) ...[
                  pw.SizedBox(height: 10),
                  _buildInfoRow(
                    email != null ? 'Email' : '',
                    email ?? '',
                    phone != null ? 'Phone Number' : '',
                    phone ?? '',
                  ),
                ],
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // 3. Interview Summary
          _buildSectionTitle('Interview Summary'),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: _borderColor, width: 0.75),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 68,
                  height: 68,
                  decoration: pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    border: pw.Border.all(color: scoreColor, width: 3.5),
                    color: _cardBg,
                  ),
                  child: pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.center,
                    children: [
                      pw.Text(
                        '$overallScore',
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: _textPrimary,
                        ),
                      ),
                      pw.Text(
                        '/100',
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 16),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        safeTitle,
                        style: pw.TextStyle(
                          fontSize: 13.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _textPrimary,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Type: ${module.title}  |  Status: $safeGrade  |  Duration: $safeDuration',
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: _textSecondary,
                        ),
                      ),
                      if (performanceSummary.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 6),
                        pw.Text(
                          performanceSummary.trim(),
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: _textSecondary,
                            lineSpacing: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // 4. Performance Analysis
          _buildSectionTitle('Performance Analysis'),
          pw.SizedBox(height: 6),
          if (metrics.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: _cardBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _borderColor, width: 0.75),
              ),
              child: pw.Text(
                'No individual skill category metrics were recorded for this session.',
                style: const pw.TextStyle(fontSize: 9.5, color: _textMuted),
              ),
            )
          else
            ...metrics.map((m) => _buildMetricRow(m)),

          if (keyStrengths.isNotEmpty ||
              areasToImprove.isNotEmpty ||
              improvementTips.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            if (keyStrengths.isNotEmpty)
              _buildBulletSection('Key Strengths', keyStrengths),
            if (areasToImprove.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              _buildBulletSection('Areas to Improve', areasToImprove),
            ],
            if (improvementTips.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              _buildBulletSection('Actionable Tips', improvementTips),
            ],
          ],
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildSectionTitle(String title) {
    return pw.Text(
      title.toUpperCase(),
      style: pw.TextStyle(
        fontSize: 10,
        fontWeight: pw.FontWeight.bold,
        letterSpacing: 0.6,
        color: _brandAccent,
      ),
    );
  }

  static pw.Widget _buildInfoRow(
    String labelA,
    String valueA,
    String labelB,
    String valueB,
  ) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: labelA.isNotEmpty
              ? _buildInfoCell(labelA, valueA)
              : pw.SizedBox.shrink(),
        ),
        pw.SizedBox(width: 16),
        pw.Expanded(
          child: labelB.isNotEmpty
              ? _buildInfoCell(labelB, valueB)
              : pw.SizedBox.shrink(),
        ),
      ],
    );
  }

  static pw.Widget _buildInfoCell(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8.5, color: _textMuted),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: _textPrimary,
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildMetricRow(FeedbackMetric metric) {
    final maxScore = metric.maxScore > 0 ? metric.maxScore : 100;
    final clamped = metric.score.clamp(0, maxScore);
    final fillFraction = metric.progressRatio;
    final barColor = _colorForScore((fillFraction * 100).round());

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 8),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: _borderColor, width: 0.75),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                metric.title,
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: _textPrimary,
                ),
              ),
              pw.Row(
                children: [
                  if (metric.status.trim().isNotEmpty) ...[
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: pw.BoxDecoration(
                        color: _cardBg,
                        borderRadius: pw.BorderRadius.circular(3),
                        border: pw.Border.all(color: _borderColor, width: 0.5),
                      ),
                      child: pw.Text(
                        metric.status,
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                          color: barColor,
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 8),
                  ],
                  pw.Text(
                    '$clamped/$maxScore',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: _textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints?.maxWidth ?? 450;
              final fillW = (maxW * fillFraction).clamp(0.0, maxW);
              return pw.Stack(
                children: [
                  pw.Container(
                    width: maxW,
                    height: 5,
                    decoration: pw.BoxDecoration(
                      color: _trackBg,
                      borderRadius: pw.BorderRadius.circular(2.5),
                    ),
                  ),
                  if (fillW > 0)
                    pw.Container(
                      width: fillW,
                      height: 5,
                      decoration: pw.BoxDecoration(
                        color: barColor,
                        borderRadius: pw.BorderRadius.circular(2.5),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildBulletSection(String title, List<String> items) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: _cardBg,
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: _borderColor, width: 0.75),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _textPrimary,
            ),
          ),
          pw.SizedBox(height: 6),
          ...items.map(
            (item) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '-  ',
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                      color: _textSecondary,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      item,
                      style: const pw.TextStyle(
                        fontSize: 9.5,
                        color: _textSecondary,
                        lineSpacing: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String buildReportFileName(String sessionTitle, [DateTime? now]) {
    final ts = now ?? DateTime.now();
    final safeSlug = sessionTitle
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final slug = safeSlug.isNotEmpty ? safeSlug : 'Session';
    final stamp =
        '${ts.year}${ts.month.toString().padLeft(2, '0')}${ts.day.toString().padLeft(2, '0')}_'
        '${ts.hour.toString().padLeft(2, '0')}${ts.minute.toString().padLeft(2, '0')}${ts.second.toString().padLeft(2, '0')}';
    return 'DuTalk_Report_${slug}_$stamp.pdf';
  }

  static String buildShareSummaryText({
    required ProfileModel profile,
    required PracticeModule module,
    required String sessionTitle,
    required int overallScore,
    required String overallGrade,
    required String durationText,
    required List<String> keyStrengths,
  }) {
    final name = cleanProfileValue(profile.fullName);
    final programme = cleanProfileValue(profile.programme);
    final title =
        sessionTitle.trim().isNotEmpty ? sessionTitle.trim() : module.title;
    final grade = overallGrade.trim().isNotEmpty ? overallGrade.trim() : 'Evaluated';
    final duration = durationText.trim().isNotEmpty ? durationText.trim() : '0m 0s';

    final buf = StringBuffer()
      ..writeln('DuTalk Performance Report')
      ..writeln('Session: $title (${module.title})');
    if (name != null) {
      buf.writeln(
        programme != null ? 'Candidate: $name ($programme)' : 'Candidate: $name',
      );
    }
    buf.writeln('Score: $overallScore/100 ($grade) • Duration: $duration');
    if (keyStrengths.isNotEmpty) {
      buf.writeln('Key Highlight: ${keyStrengths.first}');
    }
    return buf.toString().trim();
  }

  static Future<Directory> _resolveDownloadDirectory() async {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return Directory.systemTemp;
    }
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) return downloads;
    } catch (_) {}
    try {
      return await getApplicationDocumentsDirectory();
    } catch (_) {}
    return Directory.systemTemp;
  }

  static Future<Directory> _resolveTempDirectory() async {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return Directory.systemTemp;
    }
    try {
      return await getTemporaryDirectory();
    } catch (_) {}
    return Directory.systemTemp;
  }

  /// Writes the generated PDF to the user's Downloads directory (offline).
  static Future<File> savePdfToDownloads({
    required Uint8List pdfBytes,
    required String fileName,
  }) async {
    final dir = await _resolveDownloadDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(pdfBytes, flush: true);
    return file;
  }

  /// Writes the PDF to a temporary file and opens the OS share sheet with
  /// the PDF attachment and personalized summary text.
  static Future<File> shareReportPdf({
    required Uint8List pdfBytes,
    required String fileName,
    required String summaryText,
    required String subject,
  }) async {
    final dir = await _resolveTempDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(pdfBytes, flush: true);

    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          text: summaryText,
          subject: subject,
        ),
      );
    }
    return file;
  }
}
