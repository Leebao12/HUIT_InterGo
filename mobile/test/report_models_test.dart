import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/reports/report_models.dart';

void main() {
  test('parses a Candidate report and its published result', () {
    final report = ReportModel.fromJson({
      'id': 'report-1',
      'jobId': 'job-1',
      'reasonCode': 'FAKE_JOB',
      'description': 'The listing appears fraudulent.',
      'status': 'RESOLVED',
      'publishedReason': 'The listing was hidden after review.',
      'submittedAt': '2026-10-07T10:00:00.000Z',
    });

    expect(report.reasonLabel, 'Tin tuyển dụng giả mạo');
    expect(report.statusLabel, 'Đã xử lý');
    expect(report.publishedReason, 'The listing was hidden after review.');
    expect(report.reporterUserId, isNull);
  });

  test(
    'reads evidence metadata and action codes from the Admin report projection',
    () {
      final report = ReportModel.fromJson({
        'id': 'report-2',
        'jobId': 'job-2',
        'reasonCode': 'OTHER',
        'description': 'Additional context.',
        'status': 'REVIEWING',
        'publishedReason': null,
        'submittedAt': '2026-10-07T10:00:00.000Z',
        'reporterUserId': 'candidate-1',
        'evidence': [
          {'id': 'file-1', 'mediaType': 'image/png', 'sizeBytes': 100},
        ],
        'resolutionActions': ['WARNING'],
      });

      expect(report.reporterUserId, 'candidate-1');
      expect(report.evidence.single['mediaType'], 'image/png');
      expect(report.resolutionActions, ['WARNING']);
    },
  );
}
