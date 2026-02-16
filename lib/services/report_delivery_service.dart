import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/database_provider.dart';
import 'pdf_service.dart';

/// Report Delivery Service - Handles delivery of reports via multiple channels
class ReportDeliveryService {
  static final ReportDeliveryService _instance = ReportDeliveryService._internal();
  factory ReportDeliveryService() => _instance;
  ReportDeliveryService._internal();

  final PDFService _pdfService = PDFService();

  /// Deliver report via email
  Future<Map<String, dynamic>> deliverViaEmail({
    required Map<String, dynamic> report,
    required Map<String, dynamic> patient,
    required Map<String, dynamic> order,
    required String recipientEmail,
    Map<String, dynamic>? pathologist,
  }) async {
    try {
      // Generate PDF
      final pdfBytes = await _pdfService.generatePathologyReport(
        report: report,
        patient: patient,
        order: order,
        pathologist: pathologist,
      );

      // Create email subject and body
      final subject = 'Pathology Report - ${order['order_number']} - ${_getPatientName(patient)}';
      final body = _generateEmailBody(report, patient, order);

      // Create mailto link
      final uri = Uri(
        scheme: 'mailto',
        path: recipientEmail,
        queryParameters: {
          'subject': subject,
          'body': body,
        },
      );

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return {
          'success': true,
          'message': 'Email client opened. Please attach the PDF and send.',
          'pdfBytes': pdfBytes,
        };
      } else {
        return {
          'success': false,
          'message': 'Cannot open email client',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Deliver report via SMS
  Future<Map<String, dynamic>> deliverViaSMS({
    required Map<String, dynamic> report,
    required Map<String, dynamic> patient,
    required Map<String, dynamic> order,
    required String phoneNumber,
  }) async {
    try {
      final message = _generateSMSMessage(report, patient, order);
      final uri = Uri(
        scheme: 'sms',
        path: phoneNumber,
        queryParameters: {
          'body': message,
        },
      );

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return {
          'success': true,
          'message': 'SMS client opened',
        };
      } else {
        return {
          'success': false,
          'message': 'Cannot open SMS client',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Deliver report via WhatsApp
  Future<Map<String, dynamic>> deliverViaWhatsApp({
    required Map<String, dynamic> report,
    required Map<String, dynamic> patient,
    required Map<String, dynamic> order,
    required String phoneNumber,
  }) async {
    try {
      final message = _generateWhatsAppMessage(report, patient, order);
      final uri = Uri.parse('https://wa.me/$phoneNumber?text=${Uri.encodeComponent(message)}');

      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return {
          'success': true,
          'message': 'WhatsApp opened',
        };
      } else {
        return {
          'success': false,
          'message': 'Cannot open WhatsApp',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Generate PDF and return file
  Future<Map<String, dynamic>> generatePDF({
    required Map<String, dynamic> report,
    required Map<String, dynamic> patient,
    required Map<String, dynamic> order,
    Map<String, dynamic>? pathologist,
  }) async {
    try {
      final pdfBytes = await _pdfService.generatePathologyReport(
        report: report,
        patient: patient,
        order: order,
        pathologist: pathologist,
      );

      final fileName = 'Pathology_Report_${order['order_number']}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = await _pdfService.savePDFToFile(pdfBytes, fileName);

      return {
        'success': true,
        'file': file,
        'pdfBytes': pdfBytes,
        'fileName': fileName,
        'message': 'PDF generated successfully',
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Error generating PDF: $e',
      };
    }
  }

  /// Record delivery in database
  Future<void> recordDelivery({
    required DatabaseProvider dbProvider,
    required int reportId,
    required String channel,
    required int userId,
    String? recipient,
    String? status,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      await dbProvider.db.insert('report_deliveries', {
        'report_id': reportId,
        'delivery_channel': channel,
        'delivery_status': status ?? 'sent',
        'recipient': recipient,
        'delivery_date': DateTime.now().toIso8601String(),
        'delivery_metadata': metadata != null ? _encodeMetadata(metadata) : null,
        'created_by': userId,
      });
    } catch (e) {
      throw Exception('Error recording delivery: $e');
    }
  }

  String _generateEmailBody(
    Map<String, dynamic> report,
    Map<String, dynamic> patient,
    Map<String, dynamic> order,
  ) {
    return '''
Dear Doctor,

Please find attached the pathology report for:

Patient: ${_getPatientName(patient)}
Order Number: ${order['order_number']}
Accession ID: ${report['accession_id']}
Test Type: ${order['test_type']}

This report is confidential and intended solely for your use.

Best regards,
X-PATH Laboratory
    ''';
  }

  String _generateSMSMessage(
    Map<String, dynamic> report,
    Map<String, dynamic> patient,
    Map<String, dynamic> order,
  ) {
    return '''
Pathology Report Ready
Patient: ${_getPatientName(patient)}
Order: ${order['order_number']}
Accession: ${report['accession_id']}
Please check email or portal for full report.
X-PATH Lab
    ''';
  }

  String _generateWhatsAppMessage(
    Map<String, dynamic> report,
    Map<String, dynamic> patient,
    Map<String, dynamic> order,
  ) {
    return '''
*Pathology Report Ready*

*Patient:* ${_getPatientName(patient)}
*Order Number:* ${order['order_number']}
*Accession ID:* ${report['accession_id']}
*Test Type:* ${order['test_type']}

Please check email or patient portal for the complete report.

_X-PATH Laboratory_
    ''';
  }

  String _getPatientName(Map<String, dynamic> patient) {
    final firstName = patient['first_name']?.toString() ?? '';
    final lastName = patient['last_name']?.toString() ?? '';
    return '$firstName $lastName'.trim();
  }

  String _encodeMetadata(Map<String, dynamic> metadata) {
    // Simple JSON encoding - in production, use proper JSON encoding
    return metadata.toString();
  }
}
