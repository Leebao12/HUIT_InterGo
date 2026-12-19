import { createHash } from 'node:crypto';
import { z } from 'zod';
import { loadRootEnvironment, parseRuntimeConfig } from '../src/config/env.js';
import { createFirebaseAdminServices } from '../src/auth/firebase-admin.js';
import { createPrismaClient } from '../src/db/prisma.js';
import { createFirebasePrivateObjectStore } from '../src/files/firebase-object-store.js';
import type { Prisma, PrismaClient } from '../src/generated/prisma/client.js';
import { FilePurpose } from '../src/generated/prisma/enums.js';
import { createCandidateProfileSnapshot, generateProfilePdf } from '../src/applications/profile-snapshot.js';
import { assertLocalDemoSeedEnvironment } from '../src/dev/demo-seed-policy.js';

const DemoIdentityEnvironment = z.object({
  candidateEmail: z.email().default('candidate@interngo.dev'),
  candidatePassword: z.string().min(8).default('Candidate123!'),
  recruiterEmail: z.email().default('recruiter@interngo.dev'),
  recruiterPassword: z.string().min(8).default('Recruiter123!'),
  adminEmail: z.email().default('admin@interngo.dev'),
  adminPassword: z.string().min(8).default('Admin123!'),
});

const Id = {
  company: '9f527d90-a8f0-4bb7-83e0-000000000001',
  uiUxJob: '9f527d90-a8f0-4bb7-83e0-000000000002',
  mobileJob: '9f527d90-a8f0-4bb7-83e0-000000000003',
  submittedApplication: '9f527d90-a8f0-4bb7-83e0-000000000004',
  interviewApplication: '9f527d90-a8f0-4bb7-83e0-000000000005',
  interview: '9f527d90-a8f0-4bb7-83e0-000000000006',
  conversation: '9f527d90-a8f0-4bb7-83e0-000000000007',
  candidateMessage: '9f527d90-a8f0-4bb7-83e0-000000000008',
  recruiterMessage: '9f527d90-a8f0-4bb7-83e0-000000000009',
  report: '9f527d90-a8f0-4bb7-83e0-000000000010',
  submittedSnapshot: '9f527d90-a8f0-4bb7-83e0-000000000011',
  interviewSnapshot: '9f527d90-a8f0-4bb7-83e0-000000000012',
  submittedFile: '9f527d90-a8f0-4bb7-83e0-000000000013',
  interviewFile: '9f527d90-a8f0-4bb7-83e0-000000000014',
  education: '9f527d90-a8f0-4bb7-83e0-000000000015',
  candidateApplyNotification: '9f527d90-a8f0-4bb7-83e0-000000000016',
  candidateInterviewNotification: '9f527d90-a8f0-4bb7-83e0-000000000017',
  candidateChatNotification: '9f527d90-a8f0-4bb7-83e0-000000000018',
  recruiterApplicationNotification: '9f527d90-a8f0-4bb7-83e0-000000000019',
  recruiterChatNotification: '9f527d90-a8f0-4bb7-83e0-000000000020',
  adminReportNotification: '9f527d90-a8f0-4bb7-83e0-000000000021',
  researchJob: '9f527d90-a8f0-4bb7-83e0-000000000022',
} as const;

type DemoRole = 'CANDIDATE' | 'RECRUITER' | 'ADMIN';

async function ensureDemoIdentity(
  prisma: PrismaClient,
  firebase: NonNullable<ReturnType<typeof createFirebaseAdminServices>>,
  input: { email: string; password: string; displayName: string; role: DemoRole },
): Promise<{ id: string; firebaseUid: string; email: string; role: string }> {
  const email = input.email.trim().toLowerCase();
  const currentAuthIdentity = await firebase.findUserByEmail(email);
  const firebaseIdentity = currentAuthIdentity
    ? (await firebase.updatePassword(currentAuthIdentity.uid, input.password), currentAuthIdentity)
    : await firebase.createUser({ email, password: input.password, displayName: input.displayName });

  const currentUser = await prisma.user.findUnique({ where: { email } });
  if (currentUser && currentUser.role !== input.role) {
    throw new Error(`Demo identity ${email} already exists with an incompatible database role.`);
  }
  const user = currentUser
    ? await prisma.user.update({
        where: { id: currentUser.id },
        data: { firebaseUid: firebaseIdentity.uid, displayName: input.displayName, status: 'ACTIVE' },
        select: { id: true, firebaseUid: true, email: true, role: true },
      })
    : await prisma.user.create({
        data: {
          firebaseUid: firebaseIdentity.uid,
          email,
          displayName: input.displayName,
          role: input.role,
          ...(input.role === 'CANDIDATE'
            ? { candidateProfile: { create: { fullName: input.displayName, contactEmail: email } } }
            : {}),
        },
        select: { id: true, firebaseUid: true, email: true, role: true },
      });

  if (input.role === 'CANDIDATE') {
    await prisma.candidateProfile.upsert({
      where: { userId: user.id },
      create: {
        userId: user.id,
        fullName: input.displayName,
        contactEmail: email,
        phone: '0900000000',
        introduction: 'Sinh viên thiết kế sản phẩm số, đang tìm cơ hội thực tập để học hỏi và đóng góp.',
        desiredIndustryKey: 'TECH',
        desiredEducationKey: 'BACHELOR',
        desiredLocation: 'Hà Nội',
        desiredJobTypeKey: 'INTERNSHIP',
      },
      update: {
        fullName: input.displayName,
        contactEmail: email,
        phone: '0900000000',
        introduction: 'Sinh viên thiết kế sản phẩm số, đang tìm cơ hội thực tập để học hỏi và đóng góp.',
        desiredIndustryKey: 'TECH',
        desiredEducationKey: 'BACHELOR',
        desiredLocation: 'Hà Nội',
        desiredJobTypeKey: 'INTERNSHIP',
      },
    });
    await prisma.education.upsert({
      where: { id: Id.education },
      create: {
        id: Id.education,
        candidateUserId: user.id,
        institution: 'Đại học Công nghệ Thành phố',
        program: 'Thiết kế đa phương tiện',
        degree: 'Cử nhân (đang học)',
        startDate: new Date('2023-09-01T00:00:00.000Z'),
        endDate: new Date('2027-06-30T00:00:00.000Z'),
        description: 'Đồ án tập trung vào nghiên cứu người dùng và thiết kế giao diện.',
      },
      update: { candidateUserId: user.id },
    });
  }
  return user;
}

async function seedNotifications(prisma: PrismaClient, notifications: Array<{
  id: string;
  userId: string;
  category: 'APPLICATION' | 'CHAT' | 'INTERVIEW' | 'REPORT';
  eventKey: string;
  title: string;
  body: string;
  resourceType: string;
  resourceId: string;
}>): Promise<void> {
  for (const notification of notifications) {
    await prisma.notification.upsert({ where: { id: notification.id }, create: notification, update: {} });
  }
}

async function main(): Promise<void> {
  loadRootEnvironment();
  const config = parseRuntimeConfig();
  assertLocalDemoSeedEnvironment(config);
  if (!config.databaseUrl) throw new Error('DATABASE_URL is required to seed the local development database.');

  const demo = DemoIdentityEnvironment.parse({
    candidateEmail: process.env.DEMO_CANDIDATE_EMAIL,
    candidatePassword: process.env.DEMO_CANDIDATE_PASSWORD,
    recruiterEmail: process.env.DEMO_RECRUITER_EMAIL,
    recruiterPassword: process.env.DEMO_RECRUITER_PASSWORD,
    adminEmail: process.env.DEMO_ADMIN_EMAIL,
    adminPassword: process.env.DEMO_ADMIN_PASSWORD,
  });
  const prisma = createPrismaClient(config.databaseUrl);
  const firebase = createFirebaseAdminServices(config);
  const objectStore = createFirebasePrivateObjectStore(config);
  if (!prisma) throw new Error('Unable to create the PostgreSQL client.');
  if (!firebase) throw new Error('Firebase Admin could not connect to the development Auth Emulator.');
  if (!objectStore) throw new Error('Firebase Storage Emulator is required for private application snapshots.');

  try {
    const [candidate, recruiter, admin] = await Promise.all([
      ensureDemoIdentity(prisma, firebase, {
        email: demo.candidateEmail,
        password: demo.candidatePassword,
        displayName: 'Nguyễn Minh Anh',
        role: 'CANDIDATE',
      }),
      ensureDemoIdentity(prisma, firebase, {
        email: demo.recruiterEmail,
        password: demo.recruiterPassword,
        displayName: 'Trần Hoàng Nam',
        role: 'RECRUITER',
      }),
      ensureDemoIdentity(prisma, firebase, {
        email: demo.adminEmail,
        password: demo.adminPassword,
        displayName: 'InternGo Demo Admin',
        role: 'ADMIN',
      }),
    ]);

    const company = await prisma.company.upsert({
      where: { id: Id.company },
      create: {
        id: Id.company,
        name: 'NovaTech Solutions',
        industryKey: 'TECH',
        description: 'Doanh nghiệp công nghệ hư cấu trong bộ dữ liệu demo InternGo.',
        address: '123 Đường Mẫu, Hà Nội',
        contactEmail: 'hr@novatech.example',
        contactPhone: '0000000000',
        website: 'https://novatech.example',
      },
      update: {
        name: 'NovaTech Solutions',
        industryKey: 'TECH',
        description: 'Doanh nghiệp công nghệ hư cấu trong bộ dữ liệu demo InternGo.',
        address: '123 Đường Mẫu, Hà Nội',
        contactEmail: 'hr@novatech.example',
        contactPhone: '0000000000',
        website: 'https://novatech.example',
      },
    });

    const membership = await prisma.recruiterCompany.findFirst({
      where: { companyId: company.id, recruiterUserId: recruiter.id, endedAt: null },
      select: { id: true },
    });
    if (!membership) await prisma.recruiterCompany.create({ data: { companyId: company.id, recruiterUserId: recruiter.id } });

    const skillNames = ['Figma', 'UI/UX Design', 'Flutter', 'TypeScript', 'User Research'];
    const skills = new Map<string, string>();
    for (const name of skillNames) {
      const normalizedName = name.toLowerCase();
      const skill = await prisma.skill.upsert({
        where: { normalizedName },
        create: { name, normalizedName },
        update: {},
        select: { id: true },
      });
      skills.set(name, skill.id);
    }
    for (const name of ['Figma', 'UI/UX Design', 'User Research']) {
      const skillId = skills.get(name)!;
      await prisma.candidateSkill.upsert({
        where: { candidateUserId_skillId: { candidateUserId: candidate.id, skillId } },
        create: { candidateUserId: candidate.id, skillId },
        update: {},
      });
    }

    const now = new Date();
    const jobs = [
      {
        id: Id.uiUxJob,
        title: 'UI/UX Designer Intern',
        description: 'Tham gia thiết kế trải nghiệm số cho các sản phẩm của NovaTech Solutions.',
        requirements: 'Biết Figma, có tư duy lấy người dùng làm trung tâm và đang học thiết kế hoặc công nghệ.',
        benefits: 'Có người hướng dẫn, lịch làm việc linh hoạt và cơ hội tham gia sản phẩm thật.',
        workModeKey: 'HYBRID',
        skillNames: ['Figma', 'UI/UX Design'],
      },
      {
        id: Id.mobileJob,
        title: 'Flutter Mobile Intern',
        description: 'Cùng nhóm sản phẩm phát triển ứng dụng di động Flutter và cải thiện chất lượng giao diện.',
        requirements: 'Có kiến thức Dart cơ bản, sẵn sàng học cách làm việc với REST API và Git.',
        benefits: 'Code review định kỳ, có người hướng dẫn và hỗ trợ chi phí thực tập.',
        workModeKey: 'ONSITE',
        skillNames: ['Flutter', 'TypeScript'],
      },
      {
        id: Id.researchJob,
        title: 'Product Research Intern',
        description: 'Hỗ trợ nhóm sản phẩm tổng hợp nhu cầu người dùng và kiểm tra các giả thuyết thiết kế.',
        requirements: 'Quan tâm đến nghiên cứu người dùng, biết ghi chép kết quả và trình bày insight rõ ràng.',
        benefits: 'Được tham gia phỏng vấn người dùng có hướng dẫn và làm việc cùng nhóm thiết kế.',
        workModeKey: 'HYBRID',
        skillNames: ['Figma', 'User Research'],
      },
    ];
    for (const job of jobs) {
      await prisma.job.upsert({
        where: { id: job.id },
        create: {
          id: job.id,
          companyId: company.id,
          title: job.title,
          description: job.description,
          requirements: job.requirements,
          benefits: job.benefits,
          educationRequirementKey: 'BACHELOR',
          jobTypeKey: 'INTERNSHIP',
          workModeKey: job.workModeKey,
          location: 'Hà Nội',
          applicationDeadline: new Date(now.getTime() + 60 * 24 * 60 * 60 * 1000),
          status: 'ACTIVE',
          statusHistory: {
            create: {
              fromStatus: null,
              toStatus: 'ACTIVE',
              actorType: 'SYSTEM',
              occurredAt: now,
            },
          },
        },
        update: {},
      });
      for (const skillName of job.skillNames) {
        const skillId = skills.get(skillName)!;
        await prisma.jobSkill.upsert({
          where: { jobId_skillId: { jobId: job.id, skillId } },
          create: { jobId: job.id, skillId },
          update: {},
        });
      }
    }

    const profile = await prisma.candidateProfile.findUnique({
      where: { userId: candidate.id },
      include: {
        educations: true,
        experiences: true,
        skills: { include: { skill: true } },
        personalLinks: true,
      },
    });
    if (!profile) throw new Error('The demo Candidate profile could not be loaded.');
    const profileSnapshot = createCandidateProfileSnapshot(profile, candidate.email, now);
    const pdf = await generateProfilePdf(profileSnapshot);
    const contentSha256 = createHash('sha256').update(pdf).digest('hex');

    const applicationDefinitions = [
      {
        id: Id.submittedApplication,
        snapshotId: Id.submittedSnapshot,
        fileId: Id.submittedFile,
        jobId: Id.uiUxJob,
        status: 'SUBMITTED' as const,
        objectPath: `private/users/${candidate.id}/application-snapshots/${Id.submittedApplication}.pdf`,
        history: [{ fromStatus: null, toStatus: 'SUBMITTED' as const, occurredAt: now }],
      },
      {
        id: Id.interviewApplication,
        snapshotId: Id.interviewSnapshot,
        fileId: Id.interviewFile,
        jobId: Id.mobileJob,
        status: 'INTERVIEW' as const,
        objectPath: `private/users/${candidate.id}/application-snapshots/${Id.interviewApplication}.pdf`,
        history: [
          { fromStatus: null, toStatus: 'SUBMITTED' as const, occurredAt: new Date(now.getTime() - 2 * 24 * 60 * 60 * 1000) },
          { fromStatus: 'SUBMITTED' as const, toStatus: 'REVIEWING' as const, occurredAt: new Date(now.getTime() - 24 * 60 * 60 * 1000) },
          { fromStatus: 'REVIEWING' as const, toStatus: 'INTERVIEW' as const, occurredAt: new Date(now.getTime() - 12 * 60 * 60 * 1000) },
        ],
      },
    ];
    const applications = new Map<string, string>();
    for (const definition of applicationDefinitions) {
      const existing = await prisma.application.findUnique({
        where: { candidateUserId_jobId: { candidateUserId: candidate.id, jobId: definition.jobId } },
        select: { id: true, snapshot: { select: { id: true } } },
      });
      const application = existing
        ? await prisma.application.findUniqueOrThrow({ where: { id: existing.id }, select: { id: true } })
        : await prisma.application.create({
            data: {
              id: definition.id,
              candidateUserId: candidate.id,
              jobId: definition.jobId,
              status: definition.status,
              submittedAt: definition.history[0]!.occurredAt,
              statusHistory: {
                create: definition.history.map((item) => ({
                  fromStatus: item.fromStatus,
                  toStatus: item.toStatus,
                  actorType: 'USER',
                  actorUserId: candidate.id,
                  occurredAt: item.occurredAt,
                })),
              },
            },
            select: { id: true },
          });
      applications.set(definition.jobId, application.id);

      if (!existing?.snapshot) {
        await objectStore.save(definition.objectPath, pdf, 'application/pdf');
        await prisma.storedFile.upsert({
          where: { id: definition.fileId },
          create: {
            id: definition.fileId,
            ownerUserId: candidate.id,
            purpose: FilePurpose.APPLICATION_SNAPSHOT,
            objectPath: definition.objectPath,
            mediaType: 'application/pdf',
            byteSize: BigInt(pdf.byteLength),
            sha256: contentSha256,
          },
          update: {},
        });
        await prisma.applicationSnapshot.create({
          data: {
            id: definition.snapshotId,
            applicationId: application.id,
            source: 'ELECTRONIC_PROFILE',
            profileSnapshot: profileSnapshot as unknown as Prisma.InputJsonValue,
            storedFileId: definition.fileId,
            contentSha256,
          },
        });
      }

      if (config.applicationConsent.mode === 'REQUIRED') {
        const existingConsent = await prisma.applicationConsentRecord.findUnique({
          where: { applicationId: application.id },
          select: { applicationId: true },
        });
        if (!existingConsent) {
          await prisma.applicationConsentRecord.create({
            data: {
              applicationId: application.id,
              textVersion: config.applicationConsent.textVersion ?? 'DEVELOPMENT_UNAPPROVED',
              actorUserId: candidate.id,
              companyId: company.id,
            },
          });
        }
      }
    }

    const submittedApplicationId = applications.get(Id.uiUxJob)!;
    const interviewApplicationId = applications.get(Id.mobileJob)!;
    const interviewStart = new Date(now.getTime() + 3 * 24 * 60 * 60 * 1000);
    const interview = await prisma.interview.upsert({
      where: { id: Id.interview },
      create: {
        id: Id.interview,
        applicationId: interviewApplicationId,
        round: 1,
        scheduledStart: interviewStart,
        scheduledEnd: new Date(interviewStart.getTime() + 60 * 60 * 1000),
        status: 'PENDING_CONFIRMATION',
        modeKey: 'ONLINE',
        meetingLink: 'https://meet.example.test/interngo-demo',
        history: {
          create: {
            applicationId: interviewApplicationId,
            round: 1,
            fromStatus: null,
            toStatus: 'PENDING_CONFIRMATION',
            actorType: 'USER',
            actorUserId: recruiter.id,
            occurredAt: now,
          },
        },
      },
      update: {},
      select: { id: true },
    });

    const report = await prisma.jobReport.upsert({
      where: { id: Id.report },
      create: {
        id: Id.report,
        candidateUserId: candidate.id,
        jobId: Id.mobileJob,
        reason: 'OTHER',
        description: 'Hồ sơ minh họa cho luồng kiểm duyệt trong môi trường phát triển; đây là dữ liệu tổng hợp.',
        status: 'SUBMITTED',
        history: {
          create: {
            fromStatus: null,
            toStatus: 'SUBMITTED',
            actorType: 'USER',
            actorUserId: candidate.id,
            occurredAt: now,
          },
        },
      },
      update: {},
      select: { id: true },
    });

    const conversation = await prisma.conversation.upsert({
      where: { candidateUserId_jobId: { candidateUserId: candidate.id, jobId: Id.mobileJob } },
      create: {
        id: Id.conversation,
        candidateUserId: candidate.id,
        jobId: Id.mobileJob,
        applicationId: interviewApplicationId,
      },
      update: { applicationId: interviewApplicationId },
      select: { id: true },
    });
    const candidateMessage = await prisma.chatMessage.upsert({
      where: { id: Id.candidateMessage },
      create: {
        id: Id.candidateMessage,
        conversationId: conversation.id,
        senderUserId: candidate.id,
        body: 'Em chào anh Nam, em rất mong được trao đổi thêm về vị trí thực tập.',
        clientIdempotencyKey: 'interngo-demo-candidate-message-v1',
        createdAt: new Date(now.getTime() - 5 * 60 * 1000),
      },
      update: {},
      select: { id: true, createdAt: true },
    });
    const recruiterMessage = await prisma.chatMessage.upsert({
      where: { id: Id.recruiterMessage },
      create: {
        id: Id.recruiterMessage,
        conversationId: conversation.id,
        senderUserId: recruiter.id,
        body: 'Chào Minh Anh, bên anh đã gửi lịch phỏng vấn. Em kiểm tra thông báo giúp anh nhé.',
        clientIdempotencyKey: 'interngo-demo-recruiter-message-v1',
        createdAt: new Date(now.getTime() - 3 * 60 * 1000),
      },
      update: {},
      select: { id: true, createdAt: true },
    });
    for (const [userId, message] of [[candidate.id, candidateMessage], [recruiter.id, recruiterMessage]] as const) {
      await prisma.conversationReadState.upsert({
        where: { conversationId_userId: { conversationId: conversation.id, userId } },
        create: {
          conversationId: conversation.id,
          userId,
          lastReadMessageId: message.id,
          lastReadAt: message.createdAt,
        },
        update: {},
      });
    }

    await prisma.savedJob.upsert({
      where: { candidateUserId_jobId: { candidateUserId: candidate.id, jobId: Id.uiUxJob } },
      create: { candidateUserId: candidate.id, jobId: Id.uiUxJob },
      update: {},
    });
    await seedNotifications(prisma, [
      { id: Id.candidateApplyNotification, userId: candidate.id, category: 'APPLICATION', eventKey: 'APPLICATION_SUBMITTED', title: 'Đã gửi hồ sơ', body: 'Hồ sơ UI/UX Designer Intern đã được lưu trong tài khoản demo.', resourceType: 'APPLICATION', resourceId: submittedApplicationId },
      { id: Id.candidateInterviewNotification, userId: candidate.id, category: 'INTERVIEW', eventKey: 'INTERVIEW_PENDING_CONFIRMATION', title: 'Lịch phỏng vấn mới', body: 'Vui lòng xác nhận lịch phỏng vấn cho Flutter Mobile Intern.', resourceType: 'INTERVIEW', resourceId: interview.id },
      { id: Id.candidateChatNotification, userId: candidate.id, category: 'CHAT', eventKey: 'CHAT_MESSAGE_RECEIVED', title: 'Tin nhắn mới', body: 'Trần Hoàng Nam đã gửi tin nhắn cho bạn.', resourceType: 'CONVERSATION', resourceId: conversation.id },
      { id: Id.recruiterApplicationNotification, userId: recruiter.id, category: 'APPLICATION', eventKey: 'APPLICATION_SUBMITTED', title: 'Ứng viên mới ứng tuyển', body: 'Nguyễn Minh Anh đã gửi hồ sơ cho UI/UX Designer Intern.', resourceType: 'APPLICATION', resourceId: submittedApplicationId },
      { id: Id.recruiterChatNotification, userId: recruiter.id, category: 'CHAT', eventKey: 'CHAT_MESSAGE_RECEIVED', title: 'Tin nhắn mới', body: 'Nguyễn Minh Anh đã gửi tin nhắn cho bạn.', resourceType: 'CONVERSATION', resourceId: conversation.id },
      { id: Id.adminReportNotification, userId: admin.id, category: 'REPORT', eventKey: 'JOB_REPORTED', title: 'Báo cáo việc làm mới', body: 'Có báo cáo mẫu trong hàng chờ kiểm duyệt.', resourceType: 'REPORT', resourceId: report.id },
    ]);

    console.info(`Local demo seed complete: Candidate ${candidate.email}, Recruiter ${recruiter.email}, Admin ${admin.email}; 1 Company, 3 Jobs, 2 Applications, 1 Interview, 1 Conversation, 1 Report.`);
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error: unknown) => {
  process.stderr.write(`Development seed failed: ${error instanceof Error ? error.message : 'unknown error'}\n`);
  process.exitCode = 1;
});
