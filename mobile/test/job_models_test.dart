import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/core/network/api_client.dart';
import 'package:interngo_mobile/features/jobs/job_models.dart';

void main() {
  test('parses the public Job projection and configured match reasons', () {
    final job = JobCardModel.fromJson({
      'id': '40000000-0000-4000-8000-000000000001',
      'company': {'id': 'company-1', 'name': 'InternGo Labs'},
      'title': 'Flutter Intern',
      'description': 'Build mobile features.',
      'requirements': 'Know Flutter.',
      'location': 'Ho Chi Minh City',
      'jobTypeKey': 'INTERNSHIP',
      'workModeKey': 'ONSITE',
      'salaryMin': 10000000,
      'salaryMax': 12000000,
      'salaryPeriodKey': 'MONTHLY',
      'applicationDeadline': '2026-11-01T00:00:00.000Z',
      'skills': [
        {'id': 'skill-1', 'name': 'Flutter'},
      ],
      'matchReasons': ['Kỹ năng phù hợp: Flutter'],
    });

    expect(job.title, 'Flutter Intern');
    expect(job.companyName, 'InternGo Labs');
    expect(job.skills, ['Flutter']);
    expect(job.salaryMinimum, 10000000);
    expect(job.matchReasons.single, 'Kỹ năng phù hợp: Flutter');
  });

  test('reads pagination metadata from a list envelope', () {
    final page = JobPageModel.fromApi(
      const ApiListResult(
        items: [],
        meta: {'page': 2, 'pageSize': 20, 'total': 31},
      ),
    );

    expect(page.page, 2);
    expect(page.pageSize, 20);
    expect(page.total, 31);
    expect(page.items, isEmpty);
  });

  test('rejects a Job response without its required deadline or identity', () {
    expect(
      () => JobCardModel.fromJson({'title': 'Incomplete'}),
      throwsFormatException,
    );
  });
}
