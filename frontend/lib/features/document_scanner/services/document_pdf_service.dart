import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:frontend/features/document_scanner/models/ai_document_result.dart';

class DocumentPdfService {
  /// Generates a clean, computer-typed white A4 PDF from AI-structured data & OCR text.
  static Future<Uint8List> generateCleanWhitePdf({
    required String title,
    required String extractedText,
    AiDocumentResult? aiResult,
  }) async {
    final pdf = pw.Document();
    final invoice = aiResult?.invoice;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (pw.Context context) {
          final widgets = <pw.Widget>[
            pw.Text(
              title.trim().isEmpty ? 'Scanned Document' : title.trim(),
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey900,
              ),
            ),
            if (aiResult != null) ...[
              pw.SizedBox(height: 4),
              pw.Text(
                aiResult.displayCategory.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue700,
                ),
              ),
            ],
            pw.SizedBox(height: 12),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 12),
          ];

          if (aiResult != null && aiResult.summary.trim().isNotEmpty) {
            widgets.addAll([
              pw.Text(
                'Summary',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                aiResult.summary.trim(),
                style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 3),
              ),
              pw.SizedBox(height: 14),
            ]);
          }

          if (invoice != null &&
              (invoice['invoiceNumber'] != null ||
                  invoice['invoiceDate'] != null ||
                  (invoice['totals'] is Map &&
                      invoice['totals']['grandTotal'] != null))) {
            widgets.addAll(_buildInvoiceSection(invoice));
          }

          if (extractedText.trim().isNotEmpty) {
            widgets.addAll([
              pw.Text(
                'Document Content',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                extractedText.trim(),
                style: const pw.TextStyle(fontSize: 10.5, lineSpacing: 3.5),
              ),
            ]);
          }

          return widgets;
        },
      ),
    );

    return pdf.save();
  }

  static List<pw.Widget> _buildInvoiceSection(Map<String, dynamic> invoice) {
    final items = (invoice['items'] is List) ? invoice['items'] as List : [];
    final totals = (invoice['totals'] is Map) ? invoice['totals'] as Map : {};

    return [
      pw.Text(
        'Invoice Details',
        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
      ),
      pw.SizedBox(height: 6),
      if (invoice['invoiceNumber'] != null)
        pw.Text('Invoice Number: ${invoice['invoiceNumber']}',
            style: const pw.TextStyle(fontSize: 10.5)),
      if (invoice['invoiceDate'] != null)
        pw.Text('Invoice Date: ${invoice['invoiceDate']}',
            style: const pw.TextStyle(fontSize: 10.5)),
      if (items.isNotEmpty) ...[
        pw.SizedBox(height: 8),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(
            fontSize: 9.5,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey900),
          cellStyle: const pw.TextStyle(fontSize: 9.5),
          headers: ['Description', 'Qty', 'Rate', 'Amount'],
          data: items.whereType<Map>().map((it) {
            return [
              (it['description'] ?? '').toString(),
              (it['quantity'] ?? '').toString(),
              (it['rate'] ?? '').toString(),
              (it['amount'] ?? '').toString(),
            ];
          }).toList(),
        ),
      ],
      if (totals['grandTotal'] != null) ...[
        pw.SizedBox(height: 8),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Grand Total: ${totals['grandTotal']}',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
        ),
      ],
      pw.SizedBox(height: 14),
    ];
  }
  static Future<Uint8List> generatePdf({
    required List<Uint8List> pageImages,
    List<String> pageTexts = const [],
    bool searchable = false,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    bool includePageNumbers = false,
  }) async {
    final pdf = pw.Document();

    for (var i = 0; i < pageImages.length; i++) {
      final img = pw.MemoryImage(pageImages[i]);
      final ocrText = (i < pageTexts.length) ? pageTexts[i] : '';
      final rawW = (img.width ?? 595).toDouble();
      final rawH = (img.height ?? 842).toDouble();
      // Keep exact image aspect ratio scaled to standard PDF width (595 pt)
      // so PdfPreview never runs out of memory rasterizing huge pixel dimensions.
      const targetW = 595.0;
      final targetH = rawW > 0 ? (targetW * (rawH / rawW)) : 842.0;
      final exactFormat = PdfPageFormat(targetW, targetH, marginAll: 0);

      pdf.addPage(
        pw.Page(
          pageFormat: exactFormat,
          margin: pw.EdgeInsets.zero,
          build: (pw.Context context) {
            return pw.Stack(
              children: [
                if (searchable && ocrText.isNotEmpty)
                  pw.Positioned.fill(
                    child: pw.Opacity(
                      opacity: 0.01,
                      child: pw.Text(
                        ocrText,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                  ),
                pw.Positioned.fill(
                  child: pw.Image(img, fit: pw.BoxFit.contain),
                ),
                if (includePageNumbers)
                  pw.Positioned(
                    bottom: 0,
                    right: 0,
                    child: pw.Text(
                      'Page ${i + 1} of ${pageImages.length}',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey600,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
    }

    return pdf.save();
  }
}
