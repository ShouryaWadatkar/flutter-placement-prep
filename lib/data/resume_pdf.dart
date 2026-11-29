import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/resume.dart';

/// Builds a one-column A4 resume PDF in the app's colours.
Future<Uint8List> buildResumePdf(ResumeData r) async {
  const accent = PdfColor.fromInt(0xFFE07055);
  const ink = PdfColor.fromInt(0xFF1A1A1A);
  const muted = PdfColor.fromInt(0xFF6B6B6B);

  final doc = pw.Document(title: '${r.name} - Resume', author: r.name);

  pw.Widget heading(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: accent,
            letterSpacing: 1,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Divider(color: PdfColors.grey300, thickness: 0.6, height: 1),
      ],
    ),
  );

  pw.Widget entry(ResumeEntry e) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 8),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            pw.Expanded(
              child: pw.Text(
                e.title,
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: ink,
                ),
              ),
            ),
            if (e.period.isNotEmpty)
              pw.Text(
                e.period,
                style: const pw.TextStyle(fontSize: 9.5, color: muted),
              ),
          ],
        ),
        if (e.subtitle.isNotEmpty)
          pw.Text(
            e.subtitle,
            style: const pw.TextStyle(fontSize: 10, color: muted),
          ),
        for (final b in e.bullets)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 2, left: 8),
            child: pw.Bullet(
              text: b,
              style: const pw.TextStyle(fontSize: 10, color: ink),
              bulletSize: 3,
              bulletMargin: const pw.EdgeInsets.only(top: 4, right: 6),
            ),
          ),
      ],
    ),
  );

  final contact = [
    r.email,
    r.phone,
    r.location,
  ].where((x) => x.isNotEmpty).join('  |  ');
  final links = [
    r.linkedIn,
    r.gitHub,
    r.portfolio,
  ].where((x) => x.isNotEmpty).join('  |  ');

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 36),
      build: (_) => [
        pw.Center(
          child: pw.Column(
            children: [
              pw.Text(
                r.name.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: ink,
                  letterSpacing: 1.5,
                ),
              ),
              if (contact.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    contact,
                    style: const pw.TextStyle(fontSize: 10, color: muted),
                  ),
                ),
              if (links.isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 2),
                  child: pw.Text(
                    links,
                    style: const pw.TextStyle(fontSize: 10, color: accent),
                  ),
                ),
            ],
          ),
        ),
        if (r.summary.isNotEmpty) ...[
          heading('PROFESSIONAL SUMMARY'),
          pw.Text(
            r.summary,
            style: const pw.TextStyle(
              fontSize: 10.5,
              color: ink,
              lineSpacing: 2,
            ),
          ),
        ],
        if (r.education.isNotEmpty) ...[
          heading('EDUCATION'),
          ...r.education.map(entry),
        ],
        if (r.skills.isNotEmpty) ...[
          heading('SKILLS'),
          pw.Text(
            r.skills.join('  •  '),
            style: const pw.TextStyle(fontSize: 10.5, color: ink),
          ),
        ],
        if (r.experience.isNotEmpty) ...[
          heading('EXPERIENCE'),
          ...r.experience.map(entry),
        ],
        if (r.projects.isNotEmpty) ...[
          heading('PROJECTS'),
          ...r.projects.map(entry),
        ],
        if (r.certifications.isNotEmpty) ...[
          heading('CERTIFICATIONS'),
          ...r.certifications.map(entry),
        ],
      ],
    ),
  );
  return doc.save();
}
