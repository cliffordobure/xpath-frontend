import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';

/// PDF Service for generating pathology reports
class PDFService {
  static final PDFService _instance = PDFService._internal();
  factory PDFService() => _instance;
  PDFService._internal();

  /// Generate a pathology report PDF
  Future<Uint8List> generatePathologyReport({
    required Map<String, dynamic> report,
    required Map<String, dynamic> patient,
    required Map<String, dynamic> order,
    Map<String, dynamic>? pathologist,
  }) async {
    final pdf = pw.Document();

    // Format dates
    final dateFormat = DateFormat('MMMM dd, yyyy');
    final timeFormat = DateFormat('hh:mm a');
    final signedDate = report['signed_date'] != null
        ? DateTime.parse(report['signed_date'])
        : null;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context context) {
          return [
            // Header
            _buildHeader(
              patient: patient,
              order: order,
              report: report,
              signedDate: signedDate,
              pathologist: pathologist,
            ),
            pw.SizedBox(height: 20),

            // Clinical Information
            if (report['clinical_information'] != null &&
                report['clinical_information'].toString().isNotEmpty)
              _buildSection(
                title: 'Clinical Information',
                content: report['clinical_information'].toString(),
              ),

            // Gross Description
            if (report['gross_description'] != null &&
                report['gross_description'].toString().isNotEmpty)
              _buildSection(
                title: 'Gross Description',
                content: report['gross_description'].toString(),
              ),

            // Microscopic Description
            if (report['microscopic_description'] != null &&
                report['microscopic_description'].toString().isNotEmpty)
              _buildSection(
                title: 'Microscopic Description',
                content: report['microscopic_description'].toString(),
              ),

            // Diagnosis
            _buildSection(
              title: 'Diagnosis',
              content: report['diagnosis']?.toString() ?? 'Pending',
              isBold: true,
            ),

            // Clinician Call Log
            if (report['clinician_call_log'] != null &&
                report['clinician_call_log'].toString().isNotEmpty)
              _buildSection(
                title: 'Clinician Call Log',
                content: report['clinician_call_log'].toString(),
              ),

            pw.SizedBox(height: 30),

            // Footer
            _buildFooter(
              report: report,
              signedDate: signedDate,
              pathologist: pathologist,
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildHeader({
    required Map<String, dynamic> patient,
    required Map<String, dynamic> order,
    required Map<String, dynamic> report,
    DateTime? signedDate,
    Map<String, dynamic>? pathologist,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // Lab Header
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'X-PATH Laboratory',
                  style: pw.TextStyle(
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blue900,
                  ),
                ),
                pw.Text(
                  'Histopathology Report',
                  style: pw.TextStyle(
                    fontSize: 16,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Report Type:',
                    style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
                  ),
                  pw.Text(
                    _formatReportType(report['report_type']?.toString() ?? 'final'),
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        pw.Divider(height: 20, thickness: 2, color: PdfColors.blue900),
        pw.SizedBox(height: 15),

        // Patient Information
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _buildInfoRow('Patient Name:', _getPatientName(patient)),
                  _buildInfoRow('Patient ID:', patient['patient_id']?.toString() ?? 'N/A'),
                  _buildInfoRow('Date of Birth:', _formatDate(patient['date_of_birth'])),
                  _buildInfoRow('Gender:', patient['gender']?.toString() ?? 'N/A'),
                ],
              ),
            ),
            pw.SizedBox(width: 30),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _buildInfoRow('Order Number:', order['order_number']?.toString() ?? 'N/A'),
                  _buildInfoRow('Accession ID:', report['accession_id']?.toString() ?? 'N/A'),
                  _buildInfoRow('Test Type:', order['test_type']?.toString() ?? 'N/A'),
                  _buildInfoRow('Order Date:', _formatDate(order['order_date'])),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildSection({
    required String title,
    required String content,
    bool isBold = false,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 14,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blue900,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          content,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.SizedBox(height: 15),
      ],
    );
  }

  pw.Widget _buildInfoRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 100,
            child: pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey700,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: const pw.TextStyle(fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter({
    required Map<String, dynamic> report,
    DateTime? signedDate,
    Map<String, dynamic>? pathologist,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Divider(height: 20, thickness: 1, color: PdfColors.grey300),
        if (signedDate != null && pathologist != null) ...[
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Signed by:',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    pathologist['full_name']?.toString() ?? 'N/A',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                  if (pathologist['credentials'] != null)
                    pw.Text(
                      pathologist['credentials'].toString(),
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Date Signed:',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    DateFormat('MMMM dd, yyyy').format(signedDate),
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                  pw.Text(
                    DateFormat('hh:mm a').format(signedDate),
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ),
            ],
          ),
        ] else ...[
          pw.Text(
            'Report Status: Draft',
            style: pw.TextStyle(
              fontSize: 10,
              fontStyle: pw.FontStyle.italic,
              color: PdfColors.grey600,
            ),
          ),
        ],
        pw.SizedBox(height: 20),
        pw.Divider(height: 1, color: PdfColors.grey300),
        pw.SizedBox(height: 10),
        pw.Text(
          'This is an electronically generated report. This report is confidential and intended solely for the use of the ordering physician.',
          style: pw.TextStyle(
            fontSize: 8,
            color: PdfColors.grey600,
            fontStyle: pw.FontStyle.italic,
          ),
          textAlign: pw.TextAlign.center,
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          'Report Version: ${report['report_version'] ?? 1} | Generated: ${DateFormat('MMMM dd, yyyy hh:mm a').format(DateTime.now())}',
          style: pw.TextStyle(
            fontSize: 7,
            color: PdfColors.grey500,
          ),
          textAlign: pw.TextAlign.center,
        ),
      ],
    );
  }

  String _getPatientName(Map<String, dynamic> patient) {
    final firstName = patient['first_name']?.toString() ?? '';
    final lastName = patient['last_name']?.toString() ?? '';
    return '$firstName $lastName'.trim();
  }

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'N/A';
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('MMMM dd, yyyy').format(date);
    } catch (e) {
      return dateString;
    }
  }

  String _formatReportType(String type) {
    switch (type.toLowerCase()) {
      case 'preliminary':
        return 'Preliminary';
      case 'final':
        return 'Final';
      case 'amended':
        return 'Amended';
      case 'addendum':
        return 'Addendum';
      default:
        return type;
    }
  }

  /// Save PDF to file
  Future<File> savePDFToFile(Uint8List pdfBytes, String fileName) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(pdfBytes);
    return file;
  }

  /// Share/Print PDF
  Future<void> sharePDF(Uint8List pdfBytes, String fileName) async {
    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );
  }
}
