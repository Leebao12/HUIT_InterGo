import 'package:flutter_test/flutter_test.dart';
import 'package:interngo_mobile/features/jobs/job_models.dart';
import 'package:interngo_mobile/features/jobs/recruiter_job_model.dart';

void main() {
  test('JobCardModel parses verification status, viewCount, and screeningQuestions', () {
    final job = JobCardModel.fromJson({
      'id': 'job-1',
      'title': 'Flutter Intern',
      'description': 'Build Flutter UI',
      'requirements': 'Dart & Flutter',
      'company': {'name': 'Acme Tech', 'verificationStatus': 'VERIFIED'},
      'applicationDeadline': '2026-12-31T00:00:00.000Z',
      'viewCount': 42,
      'screeningQuestions': [
        {
          'id': 'q1',
          'question': 'How many days per week can you work?',
          'required': true,
        },
        {
          'id': 'q2',
          'question': 'Link GitHub?',
          'required': false,
        },
      ],
      'skills': ['Flutter', 'Dart'],
    });

    expect(job.companyVerificationStatus, 'VERIFIED');
    expect(job.isCompanyVerified, isTrue);
    expect(job.viewCount, 42);
    expect(job.screeningQuestions, hasLength(2));
    expect(job.screeningQuestions.first.id, 'q1');
    expect(job.screeningQuestions.first.required, isTrue);
    expect(job.screeningQuestions.last.required, isFalse);
  });

  test('RecruiterJobModel parses viewCount and screeningQuestions', () {
    final job = RecruiterJobModel.fromJson({
      'id': 'job-2',
      'title': 'Backend Intern',
      'status': 'ACTIVE',
      'moderationStatus': 'VISIBLE',
      'applicationDeadline': '2026-12-31T00:00:00.000Z',
      'description': 'NodeJS backend',
      'requirements': 'TypeScript',
      'skillIds': ['s1'],
      'viewCount': 15,
      'screeningQuestions': [
        {'id': 'q1', 'question': 'Experience with SQL?', 'required': true},
      ],
    });

    expect(job.viewCount, 15);
    expect(job.screeningQuestions, hasLength(1));
    expect(job.screeningQuestions.first.question, 'Experience with SQL?');
  });
}
