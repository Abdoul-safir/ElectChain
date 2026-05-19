import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/candidate_model.dart';
import '../models/election_model.dart';

class PdfExportService {
  PdfExportService._();
  static final PdfExportService instance = PdfExportService._();

  /// Per-voter receipt PDF. Acts as a personal record that the vote was
  /// counted (receipt token + timestamp). Includes the candidate the voter
  /// chose — the receipt itself does not appear in any organizer-visible
  /// surface, so ballot secrecy is preserved.
  Future<Uint8List> buildVoteReceipt({
    required ElectionModel  election,
    required CandidateModel candidate,
    required String         receiptToken,
    required DateTime       castAt,
    String?                 voterName,
    String?                 voterEmail,
    String?                 organizationName,
  }) async {
    final fmt = DateFormat('EEEE, d MMMM y \'at\' HH:mm');
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(48, 56, 48, 40),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // ---- Header ----
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (organizationName != null)
                      pw.Text(organizationName.toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.grey700,
                            letterSpacing: 1.2,
                            fontWeight: pw.FontWeight.bold,
                          )),
                    pw.SizedBox(height: 4),
                    pw.Text('Vote receipt',
                        style: pw.TextStyle(
                          fontSize: 26,
                          fontWeight: pw.FontWeight.bold,
                          color: _navy,
                        )),
                  ],
                ),
                pw.Container(
                  width: 52, height: 52,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.green50,
                    borderRadius: pw.BorderRadius.circular(26),
                  ),
                  child: pw.Center(
                    child: pw.Text('OK',
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.green800,
                        )),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 6),
            pw.Container(
              height: 2, width: double.infinity,
              color: _navy,
            ),
            pw.SizedBox(height: 28),

            // ---- Confirmation line ----
            pw.Text('Your ballot has been recorded.',
                style: pw.TextStyle(
                  fontSize: 14, fontWeight: pw.FontWeight.bold,
                  color: _navy,
                )),
            pw.SizedBox(height: 4),
            pw.Text(
              'This document confirms that your vote was successfully cast and '
              'stored in the election register. Keep it as a personal record.',
              style: const pw.TextStyle(
                fontSize: 10.5, color: PdfColors.grey700, height: 1.4,
              ),
            ),
            pw.SizedBox(height: 24),

            // ---- Receipt block ----
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(8),
                border: pw.Border.all(color: PdfColors.grey300),
              ),
              child: _kvTable(rows: [
                ['Election',     election.title],
                if (voterName != null && voterName.isNotEmpty)
                  ['Voter',       voterName],
                if (voterEmail != null && voterEmail.isNotEmpty)
                  ['Email',       voterEmail],
                ['Choice',        candidate.name],
                ['Cast at',       fmt.format(castAt.toLocal())],
                ['Receipt ID',    receiptToken],
              ]),
            ),
            pw.SizedBox(height: 24),

            // ---- Verification block ----
            pw.Text('How verification works',
                style: pw.TextStyle(
                    fontSize: 11, fontWeight: pw.FontWeight.bold, color: _navy)),
            pw.SizedBox(height: 6),
            pw.Text(
              'The Receipt ID above is the unique identifier of your ballot in '
              'the election register. If the organizer publishes a list of '
              'cast-ballot receipts after the election closes, you can locate '
              'your Receipt ID there to confirm that your vote was included in '
              'the tally — without revealing how you voted.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800, height: 1.45),
            ),

            pw.Spacer(),

            // ---- Footer ----
            pw.Divider(color: PdfColors.grey400),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Election ID', style: _smallLabel),
                    pw.Text(election.id, style: _smallMono),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Issued', style: _smallLabel),
                    pw.Text(fmt.format(DateTime.now().toLocal()), style: _smallMono),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  static const PdfColor _navy = PdfColor.fromInt(0xFF1B3B6F);

  /// Generates a one-page certificate-style PDF from a closed election's
  /// frozen final_results snapshot. Returns the PDF bytes.
  Future<Uint8List> buildElectionResults({
    required ElectionModel election,
    required int           invitedCount,
    String?                organizationName,
  }) async {
    if (!election.isClosed) {
      throw StateError('PDF export is only available after the election closes.');
    }

    final results = election.finalResults ?? const <String, dynamic>{};
    final rows = results.entries
        .map((e) => _ResultRow(
              name:  (e.value as Map)['name']       as String,
              count: (e.value as Map)['vote_count'] as int,
            ))
        .toList()
      ..sort((a, b) => b.count.compareTo(a.count));

    final totalVotes = election.totalVotes ?? rows.fold<int>(0, (a, r) => a + r.count);
    final turnout = invitedCount == 0 ? 0.0 : (totalVotes / invitedCount) * 100;
    final fmt = DateFormat('yyyy-MM-dd HH:mm');

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 48, 40, 36),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (organizationName != null) ...[
                pw.Text(organizationName,
                    style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey600)),
                pw.SizedBox(height: 4),
              ],
              pw.Text('Official Election Results',
                  style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 4),
              pw.Container(
                width: double.infinity,
                height: 2,
                color: PdfColors.indigo,
              ),
              pw.SizedBox(height: 20),
              pw.Text(election.title,
                  style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold,
                      color: PdfColors.indigo700)),
              if (election.description?.isNotEmpty ?? false) ...[
                pw.SizedBox(height: 4),
                pw.Text(election.description!,
                    style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700)),
              ],
              pw.SizedBox(height: 18),
              _kvTable(rows: [
                ['Voting opened',     fmt.format(election.startAt.toLocal())],
                ['Voting closed',     fmt.format(election.endAt.toLocal())],
                ['Tally frozen at',
                  election.closedAt == null ? '—' : fmt.format(election.closedAt!.toLocal())],
                ['Eligible voters',   '$invitedCount'],
                ['Ballots cast',      '$totalVotes'],
                ['Participation',     '${turnout.toStringAsFixed(1)} %'],
              ]),
              pw.SizedBox(height: 24),
              pw.Text('Candidate breakdown',
                  style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              _resultTable(rows: rows, totalVotes: totalVotes),
              pw.Spacer(),
              pw.Divider(),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Election ID', style: _smallLabel),
                      pw.Text(election.id, style: _smallMono),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text('Generated', style: _smallLabel),
                      pw.Text(fmt.format(DateTime.now().toLocal()), style: _smallMono),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'This report was generated automatically from the frozen final_results '
                'snapshot recorded by the close_election function at the moment the '
                'organizer closed the election. Vote counts cannot be modified after close.',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600,
                    fontStyle: pw.FontStyle.italic),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static const _smallLabel = pw.TextStyle(fontSize: 7, color: PdfColors.grey600);
  static const _smallMono  = pw.TextStyle(fontSize: 8);

  pw.Widget _kvTable({required List<List<String>> rows}) {
    return pw.Table(
      columnWidths: const {
        0: pw.FlexColumnWidth(2),
        1: pw.FlexColumnWidth(3),
      },
      children: rows
          .map((r) => pw.TableRow(children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 3),
                  child: pw.Text(r[0],
                      style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
                ),
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 3),
                  child: pw.Text(r[1],
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ),
              ]))
          .toList(),
    );
  }

  pw.Widget _resultTable({
    required List<_ResultRow> rows,
    required int totalVotes,
  }) {
    if (rows.isEmpty) {
      return pw.Text('No candidates were registered for this election.',
          style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700));
    }
    final maxCount = rows.first.count.toDouble().clamp(1, double.infinity);

    return pw.Column(
      children: rows.asMap().entries.map((entry) {
        final i = entry.key;
        final r = entry.value;
        final pct = totalVotes == 0 ? 0.0 : (r.count / totalVotes) * 100;
        final barWidth = (r.count / maxCount) * 220;
        return pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.SizedBox(
                width: 20,
                child: pw.Text('${i + 1}.',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: i == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                      color: i == 0 ? PdfColors.green800 : PdfColors.grey800,
                    )),
              ),
              pw.SizedBox(
                width: 140,
                child: pw.Text(r.name,
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: i == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                    )),
              ),
              pw.Container(
                width: barWidth.toDouble(),
                height: 14,
                color: i == 0 ? PdfColors.green600 : PdfColors.indigo400,
              ),
              pw.SizedBox(width: 8),
              pw.Text(
                '${r.count} (${pct.toStringAsFixed(1)}%)',
                style: const pw.TextStyle(fontSize: 11),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _ResultRow {
  final String name;
  final int    count;
  const _ResultRow({required this.name, required this.count});
}
