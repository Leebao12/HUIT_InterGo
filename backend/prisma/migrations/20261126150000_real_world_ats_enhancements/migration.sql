CREATE TYPE "CompanyVerificationStatus" AS ENUM ('UNVERIFIED', 'PENDING', 'VERIFIED', 'REJECTED');

ALTER TYPE "NotificationCategory" ADD VALUE IF NOT EXISTS 'JOB_ALERT';

ALTER TABLE "candidate_profiles"
  ADD COLUMN "is_open_to_work" BOOLEAN NOT NULL DEFAULT true;

ALTER TABLE "companies"
  ADD COLUMN "verification_status" "CompanyVerificationStatus" NOT NULL DEFAULT 'UNVERIFIED',
  ADD COLUMN "verification_note" TEXT,
  ADD COLUMN "verified_at" TIMESTAMPTZ(6),
  ADD COLUMN "verified_by_id" UUID;

ALTER TABLE "jobs"
  ADD COLUMN "view_count" INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN "screening_questions" JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE "applications"
  ADD COLUMN "screening_answers" JSONB NOT NULL DEFAULT '[]'::jsonb;

CREATE TABLE "job_alerts" (
  "id" UUID NOT NULL DEFAULT gen_random_uuid(),
  "candidate_user_id" UUID NOT NULL,
  "keyword" VARCHAR(160),
  "industry_key" VARCHAR(100),
  "location" VARCHAR(160),
  "job_type_key" VARCHAR(100),
  "work_mode_key" VARCHAR(100),
  "salary_min" DECIMAL(14,2),
  "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "job_alerts_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "job_alerts_candidate_user_id_created_at_idx" ON "job_alerts"("candidate_user_id", "created_at");

ALTER TABLE "job_alerts"
  ADD CONSTRAINT "job_alerts_candidate_user_id_fkey"
  FOREIGN KEY ("candidate_user_id") REFERENCES "users"("id")
  ON DELETE CASCADE ON UPDATE CASCADE;
