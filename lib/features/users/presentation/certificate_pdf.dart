import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Creates a printable completion summary from the currently available data.
Future<Uint8List> buildCourseSummaryPdf({
  required String studentName,
  required String studentNim,
  required String courseTitle,
  required String courseId,
  required DateTime exportedAt,
}) async {
  final navy = PdfColor.fromInt(0xFF091B38);
  final gold = PdfColor.fromInt(0xFFC5A75D);
  final regular = pw.Font.times();
  final bold = pw.Font.timesBold();
  final italic = pw.Font.timesItalic();
  final fallback = pw.Font.ttf(
    await rootBundle.load('assets/fonts/roboto-regular.ttf'),
  );
  final pdf = pw.Document(
    title: 'Ringkasan penyelesaian kursus SIPAPIN',
    author: 'SIPAPIN',
  );
  final months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final date =
      '${exportedAt.day} ${months[exportedAt.month - 1]} ${exportedAt.year}';

  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: pw.EdgeInsets.zero,
      theme: pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        italic: italic,
        fontFallback: [fallback],
      ),
      build: (_) => pw.Stack(
        children: [
          pw.Positioned.fill(child: pw.Container(color: PdfColors.white)),
          pw.Positioned(
            left: 22,
            right: 22,
            top: 10,
            bottom: 18,
            child: pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: navy, width: 3),
              ),
            ),
          ),
          pw.Positioned(
            left: 30,
            right: 30,
            top: 18,
            bottom: 26,
            child: pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: gold, width: 1),
              ),
            ),
          ),
          pw.Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: pw.Container(height: 8, color: gold),
          ),
          pw.Positioned(
            left: 0,
            right: 0,
            top: 8,
            child: pw.Container(
              height: 100,
              color: navy,
              alignment: pw.Alignment.center,
              child: pw.Text(
                'SIPAPIN LEARNING LAB',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  font: bold,
                  fontSize: 34,
                  color: PdfColors.white,
                ),
              ),
            ),
          ),
          pw.Positioned(
            left: 0,
            right: 0,
            top: 108,
            child: pw.Container(height: 7, color: gold),
          ),
          pw.Positioned(
            left: 0,
            right: 0,
            top: 88,
            child: pw.Center(
              child: pw.Container(
                width: 102,
                height: 102,
                padding: const pw.EdgeInsets.all(5),
                decoration: pw.BoxDecoration(
                  shape: pw.BoxShape.circle,
                  color: gold,
                ),
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(5),
                  decoration: pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    color: navy,
                    border: pw.Border.all(color: PdfColors.white, width: 1),
                  ),
                  child: pw.Container(
                    alignment: pw.Alignment.center,
                    decoration: pw.BoxDecoration(
                      shape: pw.BoxShape.circle,
                      border: pw.Border.all(color: gold, width: 2),
                    ),
                    child: pw.Column(
                      mainAxisSize: pw.MainAxisSize.min,
                      children: [
                        pw.Text(
                          '*',
                          style: pw.TextStyle(
                            font: bold,
                            fontSize: 20,
                            color: gold,
                          ),
                        ),
                        pw.Row(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Container(
                              width: 19,
                              height: 25,
                              decoration: pw.BoxDecoration(
                                border: pw.Border.all(color: gold, width: 2),
                              ),
                            ),
                            pw.SizedBox(width: 2),
                            pw.Container(
                              width: 19,
                              height: 25,
                              decoration: pw.BoxDecoration(
                                border: pw.Border.all(color: gold, width: 2),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          pw.Positioned(
            left: 60,
            right: 60,
            top: 205,
            bottom: 86,
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: pw.Text(
                    'CERTIFICATE OF COMPLETION',
                    style: pw.TextStyle(font: bold, fontSize: 35, color: navy),
                  ),
                ),
                pw.Text(
                  'Diberikan kepada:',
                  style: pw.TextStyle(font: italic, fontSize: 20, color: navy),
                ),
                pw.SizedBox(
                  width: 650,
                  height: 58,
                  child: pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    child: pw.Text(
                      studentName,
                      style: pw.TextStyle(
                        font: regular,
                        fontSize: 48,
                        color: navy,
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(
                  width: 650,
                  height: 65,
                  child: pw.FittedBox(
                    fit: pw.BoxFit.scaleDown,
                    child: pw.Text(
                      courseTitle,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        font: regular,
                        fontSize: 30,
                        color: navy,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.Positioned(
            left: 48,
            right: 48,
            bottom: 45,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Text(
                    'NIM: $studentNim',
                    maxLines: 1,
                    style: pw.TextStyle(
                      font: regular,
                      fontSize: 10,
                      color: navy,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    'Tanggal ekspor: $date',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: regular,
                      fontSize: 10,
                      color: navy,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    'ID kursus: $courseId',
                    maxLines: 1,
                    textAlign: pw.TextAlign.right,
                    style: pw.TextStyle(
                      font: regular,
                      fontSize: 9,
                      color: navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.Positioned(
            left: 40,
            right: 40,
            bottom: 30,
            child: pw.Text(
              'Ringkasan progres belajar. Bukan sertifikat resmi atau dokumen terverifikasi.',
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: regular,
                fontSize: 8,
                color: PdfColors.grey700,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return pdf.save();
}
