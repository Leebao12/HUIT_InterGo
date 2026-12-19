import type { Prisma } from '../generated/prisma/client.js';
import type { ConfiguredCatalogs } from '../config/env.js';

export function publicJobWhere(at: Date, catalogs: ConfiguredCatalogs): Prisma.JobWhereInput {
  return {
    status: 'ACTIVE',
    moderationStatus: 'NORMAL',
    applicationDeadline: { gt: at },
    title: { not: '' },
    description: { not: '' },
    requirements: { not: '' },
    jobTypeKey: { in: catalogs.jobTypes.map(({ key }) => key) },
    workModeKey: { in: catalogs.workModes.map(({ key }) => key) },
    location: { not: '' },
    skills: { some: {} },
    company: {
      is: {
        name: { not: '' },
        industryKey: { in: catalogs.industries.map(({ key }) => key) },
        description: { not: '' },
        address: { not: '' },
        contactEmail: { not: '' },
        contactPhone: { not: '' },
        recruiters: { some: { endedAt: null, recruiter: { status: 'ACTIVE' } } },
      },
    },
  };
}
