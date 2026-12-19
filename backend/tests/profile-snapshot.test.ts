import { describe, expect, it } from 'vitest';
import { createCandidateProfileSnapshot, generateProfilePdf } from '../src/applications/profile-snapshot.js';

describe('immutable Candidate profile snapshots', () => {
  it('captures the profile fields and deterministic date-only education values', () => {
    const snapshot = createCandidateProfileSnapshot({
      fullName: 'Nguyễn An',
      phone: null,
      contactEmail: null,
      introduction: 'Sinh viên kỹ thuật.',
      desiredIndustryKey: 'TECH',
      desiredEducationKey: null,
      desiredLocation: 'Ho Chi Minh City',
      desiredJobTypeKey: 'INTERNSHIP',
      educations: [{
        institution: 'University', program: 'Software Engineering', degree: 'Bachelor',
        startDate: new Date('2022-09-01T00:00:00.000Z'), endDate: null, description: null,
      }],
      experiences: [],
      skills: [{ skill: { name: 'Flutter' } }],
      personalLinks: [{ label: 'Portfolio', url: 'https://example.test' }],
    }, 'account@example.test', new Date('2026-10-07T10:00:00.000Z'));

    expect(snapshot.capturedAt).toBe('2026-10-07T10:00:00.000Z');
    expect(snapshot.profile.email).toBe('account@example.test');
    expect(snapshot.profile.educations[0].startedAt).toBe('2022-09-01');
    expect(snapshot.profile.skills).toEqual(['Flutter']);
    expect(JSON.stringify(snapshot)).not.toContain('objectPath');
  });

  it('generates a PDF with the bundled Vietnamese font', async () => {
    const snapshot = createCandidateProfileSnapshot({
      fullName: 'Nguyễn An', phone: '0900000000', contactEmail: 'an@example.test',
      introduction: 'Ứng viên thực tập phần mềm.', desiredIndustryKey: 'TECH',
      desiredEducationKey: 'BACHELOR', desiredLocation: 'Hồ Chí Minh', desiredJobTypeKey: 'INTERNSHIP',
      educations: [], experiences: [], skills: [{ skill: { name: 'Lập trình' } }], personalLinks: [],
    }, 'an@example.test', new Date('2026-10-07T00:00:00.000Z'));
    const pdf = await generateProfilePdf(snapshot);

    expect(pdf.subarray(0, 5).toString()).toBe('%PDF-');
    expect(pdf.byteLength).toBeGreaterThan(1000);
  });
});
