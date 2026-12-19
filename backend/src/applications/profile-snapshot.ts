import { existsSync } from 'node:fs';
import { resolve } from 'node:path';
import PDFDocument from 'pdfkit';
import { createConcurrencyLimiter } from '../shared/concurrency.js';

const runPdfLimited = createConcurrencyLimiter(2);

type ProfileForSnapshot = {
  fullName: string;
  phone: string | null;
  contactEmail: string | null;
  introduction: string | null;
  desiredIndustryKey: string | null;
  desiredEducationKey: string | null;
  desiredLocation: string | null;
  desiredJobTypeKey: string | null;
  educations: Array<{
    institution: string | null;
    program: string | null;
    degree: string | null;
    startDate: Date | null;
    endDate: Date | null;
    description: string | null;
  }>;
  experiences: Array<{
    organization: string | null;
    title: string | null;
    startDate: Date | null;
    endDate: Date | null;
    description: string | null;
  }>;
  skills: Array<{ skill: { name: string } }>;
  personalLinks: Array<{ label: string; url: string }>;
};

export type CandidateProfileSnapshot = {
  schemaVersion: 1;
  capturedAt: string;
  profile: {
    fullName: string;
    email: string;
    phone: string;
    introduction: string | null;
    desiredIndustryKey: string | null;
    desiredEducationKey: string | null;
    desiredLocation: string | null;
    desiredJobTypeKey: string | null;
    educations: Array<{
      institution: string | null;
      program: string | null;
      degree: string | null;
      startedAt: string | null;
      endedAt: string | null;
      description: string | null;
    }>;
    experiences: Array<{
      organization: string | null;
      title: string | null;
      startedAt: string | null;
      endedAt: string | null;
      description: string | null;
    }>;
    skills: string[];
    links: Array<{ label: string; url: string }>;
  };
};

function dateOnly(value: Date | null): string | null {
  return value ? value.toISOString().slice(0, 10) : null;
}

export function createCandidateProfileSnapshot(
  profile: ProfileForSnapshot,
  accountEmail: string,
  capturedAt: Date,
): CandidateProfileSnapshot {
  return {
    schemaVersion: 1,
    capturedAt: capturedAt.toISOString(),
    profile: {
      fullName: profile.fullName,
      email: profile.contactEmail ?? accountEmail,
      phone: profile.phone ?? '',
      introduction: profile.introduction,
      desiredIndustryKey: profile.desiredIndustryKey,
      desiredEducationKey: profile.desiredEducationKey,
      desiredLocation: profile.desiredLocation,
      desiredJobTypeKey: profile.desiredJobTypeKey,
      educations: profile.educations.map(({ institution, program, degree, startDate, endDate, description }) => ({
        institution, program, degree, startedAt: dateOnly(startDate), endedAt: dateOnly(endDate), description,
      })),
      experiences: profile.experiences.map(({ organization, title, startDate, endDate, description }) => ({
        organization, title, startedAt: dateOnly(startDate), endedAt: dateOnly(endDate), description,
      })),
      skills: profile.skills.map(({ skill }) => skill.name),
      links: profile.personalLinks.map(({ label, url }) => ({ label, url })),
    },
  };
}

function formatDateRange(start: string | null, end: string | null): string {
  if (!start && !end) return '';
  return `${start ?? '—'} – ${end ?? 'Present'}`;
}

export async function generateProfilePdf(snapshot: CandidateProfileSnapshot, fontPath?: string): Promise<Buffer> {
  const resolvedFontPath = fontPath ?? resolve(process.cwd(), 'assets/fonts/BeVietnamPro-Regular.ttf');
  if (!existsSync(resolvedFontPath)) throw new Error(`The embedded PDF font is missing: ${resolvedFontPath}`);

  return runPdfLimited(() => new Promise<Buffer>((resolveBuffer, reject) => {
    const document = new PDFDocument({ size: 'A4', margin: 48 });
    const chunks: Buffer[] = [];
    document.registerFont('BeVietnamPro', resolvedFontPath);
    document.font('BeVietnamPro').fontSize(22).text(snapshot.profile.fullName || 'Candidate profile');
    document.moveDown(0.3).fontSize(10).fillColor('#475569')
      .text([snapshot.profile.email, snapshot.profile.phone].filter(Boolean).join(' • '));

    const section = (title: string) => {
      document.moveDown(1).fillColor('#0f172a').fontSize(14).text(title);
      document.moveDown(0.25).fillColor('#334155').fontSize(10);
    };
    const paragraph = (value: string | null | undefined) => {
      if (value?.trim()) document.text(value.trim(), { paragraphGap: 3 });
    };

    if (snapshot.profile.introduction) {
      section('Giới thiệu');
      paragraph(snapshot.profile.introduction);
    }
    section('Định hướng');
    paragraph([
      snapshot.profile.desiredIndustryKey ? `Lĩnh vực: ${snapshot.profile.desiredIndustryKey}` : '',
      snapshot.profile.desiredEducationKey ? `Trình độ: ${snapshot.profile.desiredEducationKey}` : '',
      snapshot.profile.desiredLocation ? `Địa điểm: ${snapshot.profile.desiredLocation}` : '',
      snapshot.profile.desiredJobTypeKey ? `Loại công việc: ${snapshot.profile.desiredJobTypeKey}` : '',
    ].filter(Boolean).join(' • ') || 'Chưa cung cấp');

    section('Học vấn');
    if (snapshot.profile.educations.length === 0) paragraph('Chưa cung cấp');
    for (const education of snapshot.profile.educations) {
      document.fontSize(11).fillColor('#0f172a').text([education.program, education.degree].filter(Boolean).join(' · ') || 'Học vấn');
      document.fontSize(10).fillColor('#334155').text([education.institution, formatDateRange(education.startedAt, education.endedAt)].filter(Boolean).join(' · '));
      paragraph(education.description);
      document.moveDown(0.35);
    }

    section('Kinh nghiệm');
    if (snapshot.profile.experiences.length === 0) paragraph('Chưa cung cấp');
    for (const experience of snapshot.profile.experiences) {
      document.fontSize(11).fillColor('#0f172a').text([experience.title, experience.organization].filter(Boolean).join(' · ') || 'Kinh nghiệm');
      document.fontSize(10).fillColor('#334155').text(formatDateRange(experience.startedAt, experience.endedAt));
      paragraph(experience.description);
      document.moveDown(0.35);
    }

    section('Kỹ năng');
    paragraph(snapshot.profile.skills.join(' · ') || 'Chưa cung cấp');
    section('Liên kết');
    if (snapshot.profile.links.length === 0) paragraph('Chưa cung cấp');
    for (const link of snapshot.profile.links) paragraph(`${link.label}: ${link.url}`);

    document.on('data', (chunk: Buffer | string) => chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk)));
    document.on('end', () => resolveBuffer(Buffer.concat(chunks)));
    document.on('error', reject);
    document.end();
  }));
}
