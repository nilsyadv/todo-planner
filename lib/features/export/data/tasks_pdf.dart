import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/task_export.dart';

/// The built-in PDF font covers Latin text only; other scripts become `?`
/// (the CSV export keeps every language).
String pdfSafe(String v) => String.fromCharCodes(
  v.runes.map((c) => c < 0x20 || (c > 0x7E && c < 0xA0) || c > 0xFF ? 0x3F : c),
);

/// A simple table of tasks as a PDF (A4 landscape, several pages if needed).
Future<Uint8List> buildTasksPdf(
  List<ExportRow> rows, {
  required String title,
}) async {
  final doc = pw.Document(title: title);
  const headers = ['Title', 'Category', 'Due', 'Priority', 'Status', 'Repeats'];
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      header: (_) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 12),
        child: pw.Text(
          pdfSafe(title),
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
        ),
      ),
      build: (_) => [
        if (rows.isEmpty)
          pw.Text('No tasks.')
        else
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: [
              for (final r in rows)
                [
                  pdfSafe(r.title),
                  pdfSafe(r.category),
                  r.due,
                  r.priority,
                  r.status,
                  pdfSafe(r.repeats),
                ],
            ],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.grey300,
            ),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignment: pw.Alignment.centerLeft,
            columnWidths: {
              0: const pw.FlexColumnWidth(4),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(2.2),
              3: const pw.FlexColumnWidth(1.3),
              4: const pw.FlexColumnWidth(1.3),
              5: const pw.FlexColumnWidth(2),
            },
          ),
      ],
    ),
  );
  return doc.save();
}
