-- CreateSchema
CREATE SCHEMA IF NOT EXISTS "public";

-- CreateEnum
CREATE TYPE "UserRole" AS ENUM ('CANDIDATE', 'RECRUITER', 'ADMIN');

-- CreateEnum
CREATE TYPE "AccountStatus" AS ENUM ('ACTIVE', 'LOCKED', 'DISABLED');

-- CreateEnum
CREATE TYPE "JobStatus" AS ENUM ('DRAFT', 'ACTIVE', 'PAUSED', 'CLOSED', 'EXPIRED');

-- CreateEnum
CREATE TYPE "JobModerationStatus" AS ENUM ('NORMAL', 'HIDDEN');

-- CreateEnum
CREATE TYPE "ApplicationStatus" AS ENUM ('SUBMITTED', 'REVIEWING', 'INTERVIEW', 'HIRED', 'REJECTED', 'WITHDRAWN');

-- CreateEnum
CREATE TYPE "InterviewStatus" AS ENUM ('PENDING_CONFIRMATION', 'CONFIRMED', 'RESCHEDULE_REQUESTED', 'COMPLETED', 'NOT_HELD', 'CANCELLED');

-- CreateEnum
CREATE TYPE "ReportStatus" AS ENUM ('SUBMITTED', 'REVIEWING', 'RESOLVED', 'DISMISSED');

-- CreateEnum
CREATE TYPE "WithdrawReason" AS ENUM ('OTHER_OFFER', 'CHANGE_OF_PLAN', 'PERSONAL_REASON', 'OTHER');

-- CreateEnum
CREATE TYPE "RejectReason" AS ENUM ('REQUIREMENTS_MISMATCH', 'POSITION_FILLED', 'OTHER');

-- CreateEnum
CREATE TYPE "InterviewCancelRescheduleReason" AS ENUM ('SCHEDULE_CONFLICT', 'PERSONAL_REASON', 'TECHNICAL_ISSUE', 'OTHER');

-- CreateEnum
CREATE TYPE "InterviewNotHeldReason" AS ENUM ('CANDIDATE_UNAVAILABLE', 'RECRUITER_UNAVAILABLE', 'OTHER');

-- CreateEnum
CREATE TYPE "JobReportReason" AS ENUM ('FAKE_JOB', 'MISLEADING_INFO', 'INAPPROPRIATE_CONTENT', 'OTHER');

-- CreateEnum
CREATE TYPE "ModerationReason" AS ENUM ('MISLEADING', 'FRAUD', 'POLICY_VIOLATION', 'OTHER');

-- CreateEnum
CREATE TYPE "ModerationActionCode" AS ENUM ('WARNING', 'HIDE_JOB', 'LOCK_RECRUITER');

-- CreateEnum
CREATE TYPE "ApplicationDocumentSource" AS ENUM ('PRIMARY_CV', 'ELECTRONIC_PROFILE');

-- CreateEnum
CREATE TYPE "NotificationCategory" AS ENUM ('APPLICATION', 'CHAT', 'INTERVIEW', 'REPORT');

-- CreateEnum
CREATE TYPE "AdminPermissionCode" AS ENUM ('CAN_CREATE_ADMIN', 'CAN_READ_CASE_CHAT');

-- CreateEnum
CREATE TYPE "FilePurpose" AS ENUM ('CANDIDATE_CV', 'APPLICATION_SNAPSHOT', 'REPORT_EVIDENCE', 'AVATAR', 'COMPANY_LOGO', 'COMPANY_COVER');

-- CreateEnum
CREATE TYPE "RecordActorType" AS ENUM ('USER', 'SYSTEM');

-- CreateEnum
CREATE TYPE "DevicePlatform" AS ENUM ('ANDROID', 'IOS', 'WEB');

-- CreateTable
CREATE TABLE "users" (
    "id" UUID NOT NULL,
    "firebase_uid" VARCHAR(128) NOT NULL,
    "email" VARCHAR(320) NOT NULL,
    "display_name" VARCHAR(160) NOT NULL,
    "role" "UserRole" NOT NULL,
    "status" "AccountStatus" NOT NULL DEFAULT 'ACTIVE',
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "candidate_profiles" (
    "user_id" UUID NOT NULL,
    "full_name" VARCHAR(160) NOT NULL,
    "phone" VARCHAR(40),
    "contact_email" VARCHAR(320),
    "introduction" TEXT,
    "desired_industry_key" VARCHAR(100),
    "desired_education_key" VARCHAR(100),
    "desired_location" VARCHAR(160),
    "desired_job_type_key" VARCHAR(100),
    "avatar_file_id" UUID,
    "primary_cv_file_id" UUID,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "candidate_profiles_pkey" PRIMARY KEY ("user_id")
);

-- CreateTable
CREATE TABLE "educations" (
    "id" UUID NOT NULL,
    "candidate_user_id" UUID NOT NULL,
    "institution" VARCHAR(200),
    "program" VARCHAR(200),
    "degree" VARCHAR(160),
    "start_date" DATE,
    "end_date" DATE,
    "description" TEXT,

    CONSTRAINT "educations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "experiences" (
    "id" UUID NOT NULL,
    "candidate_user_id" UUID NOT NULL,
    "organization" VARCHAR(200),
    "title" VARCHAR(160),
    "start_date" DATE,
    "end_date" DATE,
    "description" TEXT,

    CONSTRAINT "experiences_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "skills" (
    "id" UUID NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "normalized_name" VARCHAR(100) NOT NULL,

    CONSTRAINT "skills_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "candidate_skills" (
    "candidate_user_id" UUID NOT NULL,
    "skill_id" UUID NOT NULL,

    CONSTRAINT "candidate_skills_pkey" PRIMARY KEY ("candidate_user_id","skill_id")
);

-- CreateTable
CREATE TABLE "stored_files" (
    "id" UUID NOT NULL,
    "owner_user_id" UUID NOT NULL,
    "purpose" "FilePurpose" NOT NULL,
    "object_path" VARCHAR(1024) NOT NULL,
    "media_type" VARCHAR(160) NOT NULL,
    "byte_size" BIGINT NOT NULL,
    "sha256" CHAR(64) NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "stored_files_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "companies" (
    "id" UUID NOT NULL,
    "name" VARCHAR(200) NOT NULL,
    "industry_key" VARCHAR(100) NOT NULL,
    "description" TEXT NOT NULL,
    "address" VARCHAR(500) NOT NULL,
    "contact_email" VARCHAR(320) NOT NULL,
    "contact_phone" VARCHAR(40) NOT NULL,
    "website" VARCHAR(2048),
    "tax_code" VARCHAR(100),
    "logo_file_id" UUID,
    "cover_file_id" UUID,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "companies_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "recruiter_companies" (
    "id" UUID NOT NULL,
    "company_id" UUID NOT NULL,
    "recruiter_user_id" UUID NOT NULL,
    "started_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "ended_at" TIMESTAMPTZ(6),
    "transfer_audit_log_id" UUID,

    CONSTRAINT "recruiter_companies_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "jobs" (
    "id" UUID NOT NULL,
    "company_id" UUID NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "description" TEXT NOT NULL,
    "requirements" TEXT NOT NULL,
    "benefits" TEXT,
    "education_requirement_key" VARCHAR(100),
    "job_type_key" VARCHAR(100),
    "work_mode_key" VARCHAR(100),
    "location" VARCHAR(200),
    "salary_minimum" DECIMAL(14,2),
    "salary_maximum" DECIMAL(14,2),
    "salary_period_key" VARCHAR(100),
    "application_deadline" TIMESTAMPTZ(6) NOT NULL,
    "status" "JobStatus" NOT NULL DEFAULT 'DRAFT',
    "moderation_status" "JobModerationStatus" NOT NULL DEFAULT 'NORMAL',
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "jobs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "job_status_history" (
    "id" UUID NOT NULL,
    "job_id" UUID NOT NULL,
    "from_status" "JobStatus",
    "to_status" "JobStatus" NOT NULL,
    "actor_type" "RecordActorType" NOT NULL,
    "actor_user_id" UUID,
    "occurred_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "job_status_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "job_moderation_history" (
    "id" UUID NOT NULL,
    "job_id" UUID NOT NULL,
    "from_status" "JobModerationStatus",
    "to_status" "JobModerationStatus" NOT NULL,
    "reason" "ModerationReason" NOT NULL,
    "detail" TEXT,
    "actor_admin_id" UUID NOT NULL,
    "audit_log_id" UUID NOT NULL,
    "occurred_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "job_moderation_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "job_skills" (
    "job_id" UUID NOT NULL,
    "skill_id" UUID NOT NULL,

    CONSTRAINT "job_skills_pkey" PRIMARY KEY ("job_id","skill_id")
);

-- CreateTable
CREATE TABLE "saved_jobs" (
    "candidate_user_id" UUID NOT NULL,
    "job_id" UUID NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "saved_jobs_pkey" PRIMARY KEY ("candidate_user_id","job_id")
);

-- CreateTable
CREATE TABLE "applications" (
    "id" UUID NOT NULL,
    "candidate_user_id" UUID NOT NULL,
    "job_id" UUID NOT NULL,
    "status" "ApplicationStatus" NOT NULL DEFAULT 'SUBMITTED',
    "submitted_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "idempotency_key" VARCHAR(200),
    "terminal_reason_code" VARCHAR(100),
    "terminal_reason_detail" TEXT,

    CONSTRAINT "applications_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "application_snapshots" (
    "id" UUID NOT NULL,
    "application_id" UUID NOT NULL,
    "source" "ApplicationDocumentSource" NOT NULL,
    "profile_snapshot" JSONB NOT NULL,
    "stored_file_id" UUID NOT NULL,
    "content_sha256" CHAR(64) NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "application_snapshots_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "application_consent_records" (
    "id" UUID NOT NULL,
    "application_id" UUID NOT NULL,
    "text_version" VARCHAR(100) NOT NULL,
    "actor_user_id" UUID NOT NULL,
    "company_id" UUID NOT NULL,
    "accepted_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "application_consent_records_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "application_status_history" (
    "id" UUID NOT NULL,
    "application_id" UUID NOT NULL,
    "from_status" "ApplicationStatus",
    "to_status" "ApplicationStatus" NOT NULL,
    "actor_type" "RecordActorType" NOT NULL,
    "actor_user_id" UUID,
    "reason_code" VARCHAR(100),
    "reason_detail" TEXT,
    "occurred_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "application_status_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "interviews" (
    "id" UUID NOT NULL,
    "application_id" UUID NOT NULL,
    "round" INTEGER NOT NULL,
    "scheduled_start" TIMESTAMPTZ(6) NOT NULL,
    "scheduled_end" TIMESTAMPTZ(6) NOT NULL,
    "proposed_start" TIMESTAMPTZ(6),
    "proposed_end" TIMESTAMPTZ(6),
    "status" "InterviewStatus" NOT NULL DEFAULT 'PENDING_CONFIRMATION',
    "mode_key" VARCHAR(100),
    "location" VARCHAR(500),
    "meeting_link" VARCHAR(2048),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "interviews_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "interview_history" (
    "id" UUID NOT NULL,
    "interview_id" UUID NOT NULL,
    "application_id" UUID NOT NULL,
    "round" INTEGER NOT NULL,
    "from_status" "InterviewStatus",
    "to_status" "InterviewStatus" NOT NULL,
    "actor_type" "RecordActorType" NOT NULL,
    "actor_user_id" UUID,
    "reason_code" VARCHAR(100),
    "reason_detail" TEXT,
    "old_start" TIMESTAMPTZ(6),
    "old_end" TIMESTAMPTZ(6),
    "proposed_start" TIMESTAMPTZ(6),
    "proposed_end" TIMESTAMPTZ(6),
    "occurred_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "interview_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "interview_evaluations" (
    "id" UUID NOT NULL,
    "interview_id" UUID NOT NULL,
    "professional_knowledge_skills" INTEGER NOT NULL,
    "communication_skills" INTEGER NOT NULL,
    "problem_solving" INTEGER NOT NULL,
    "attitude_professionalism" INTEGER NOT NULL,
    "position_fit" INTEGER NOT NULL,
    "mean_score" DECIMAL(3,2) NOT NULL,
    "submitted_by_user_id" UUID NOT NULL,
    "submitted_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "interview_evaluations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "interview_internal_notes" (
    "id" UUID NOT NULL,
    "interview_id" UUID NOT NULL,
    "note_id" UUID NOT NULL,
    "version" INTEGER NOT NULL,
    "recruiter_user_id" UUID NOT NULL,
    "body" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "interview_internal_notes_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "conversations" (
    "id" UUID NOT NULL,
    "candidate_user_id" UUID NOT NULL,
    "job_id" UUID NOT NULL,
    "application_id" UUID,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "conversations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "chat_messages" (
    "id" UUID NOT NULL,
    "conversation_id" UUID NOT NULL,
    "sender_user_id" UUID NOT NULL,
    "body" VARCHAR(4000) NOT NULL,
    "client_idempotency_key" VARCHAR(200) NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "chat_messages_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "conversation_read_states" (
    "conversation_id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "last_read_message_id" UUID,
    "last_read_at" TIMESTAMPTZ(6),

    CONSTRAINT "conversation_read_states_pkey" PRIMARY KEY ("conversation_id","user_id")
);

-- CreateTable
CREATE TABLE "notifications" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "category" "NotificationCategory" NOT NULL,
    "event_key" VARCHAR(100) NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "body" VARCHAR(1000) NOT NULL,
    "resource_type" VARCHAR(100) NOT NULL,
    "resource_id" UUID NOT NULL,
    "read_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "notifications_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "notification_preferences" (
    "user_id" UUID NOT NULL,
    "category" "NotificationCategory" NOT NULL,
    "push_enabled" BOOLEAN NOT NULL DEFAULT true,

    CONSTRAINT "notification_preferences_pkey" PRIMARY KEY ("user_id","category")
);

-- CreateTable
CREATE TABLE "device_tokens" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "token" TEXT NOT NULL,
    "token_hash" CHAR(64) NOT NULL,
    "platform" "DevicePlatform" NOT NULL,
    "revoked_at" TIMESTAMPTZ(6),
    "last_seen_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "device_tokens_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "job_reports" (
    "id" UUID NOT NULL,
    "candidate_user_id" UUID NOT NULL,
    "job_id" UUID NOT NULL,
    "reason" "JobReportReason" NOT NULL,
    "description" TEXT NOT NULL,
    "status" "ReportStatus" NOT NULL DEFAULT 'SUBMITTED',
    "resolution_reason" TEXT,
    "resolved_by_admin_id" UUID,
    "resolved_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "job_reports_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "report_evidence" (
    "id" UUID NOT NULL,
    "report_id" UUID NOT NULL,
    "stored_file_id" UUID NOT NULL,
    "media_type" VARCHAR(160) NOT NULL,
    "byte_size" BIGINT NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "report_evidence_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "moderation_actions" (
    "id" UUID NOT NULL,
    "report_id" UUID NOT NULL,
    "target_type" VARCHAR(50) NOT NULL,
    "target_id" UUID NOT NULL,
    "action" "ModerationActionCode" NOT NULL,
    "reason" "ModerationReason" NOT NULL,
    "detail" TEXT,
    "actor_admin_id" UUID NOT NULL,
    "published_at" TIMESTAMPTZ(6),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "moderation_actions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "job_report_history" (
    "id" UUID NOT NULL,
    "report_id" UUID NOT NULL,
    "from_status" "ReportStatus",
    "to_status" "ReportStatus" NOT NULL,
    "actor_type" "RecordActorType" NOT NULL,
    "actor_user_id" UUID,
    "reason" TEXT,
    "occurred_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "job_report_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "admin_permissions" (
    "id" UUID NOT NULL,
    "admin_user_id" UUID NOT NULL,
    "code" "AdminPermissionCode" NOT NULL,
    "granted_by_id" UUID NOT NULL,
    "granted_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "revoked_at" TIMESTAMPTZ(6),
    "reason" TEXT NOT NULL,

    CONSTRAINT "admin_permissions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "account_status_history" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "from_status" "AccountStatus",
    "to_status" "AccountStatus" NOT NULL,
    "actor_type" "RecordActorType" NOT NULL,
    "actor_user_id" UUID,
    "reason" TEXT NOT NULL,
    "occurred_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "account_status_history_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audit_logs" (
    "id" UUID NOT NULL,
    "actor_user_id" UUID NOT NULL,
    "action" VARCHAR(120) NOT NULL,
    "resource_type" VARCHAR(100) NOT NULL,
    "resource_id" UUID NOT NULL,
    "reason" TEXT,
    "case_id" UUID,
    "metadata" JSONB NOT NULL DEFAULT '{}',
    "request_id" VARCHAR(100),
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "otp_challenges" (
    "id" UUID NOT NULL,
    "email" VARCHAR(320) NOT NULL,
    "code_hash" CHAR(64) NOT NULL,
    "purpose" VARCHAR(50) NOT NULL,
    "issued_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" TIMESTAMPTZ(6) NOT NULL,
    "next_resend_at" TIMESTAMPTZ(6) NOT NULL,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "consumed_at" TIMESTAMPTZ(6),
    "invalidated_at" TIMESTAMPTZ(6),
    "ip_hash" CHAR(64),

    CONSTRAINT "otp_challenges_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "outbox_events" (
    "id" UUID NOT NULL,
    "event_type" VARCHAR(160) NOT NULL,
    "event_version" INTEGER NOT NULL DEFAULT 1,
    "aggregate_type" VARCHAR(100) NOT NULL,
    "aggregate_id" UUID NOT NULL,
    "payload" JSONB NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "available_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "delivered_at" TIMESTAMPTZ(6),
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "last_error_code" VARCHAR(100),

    CONSTRAINT "outbox_events_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "idempotency_records" (
    "id" UUID NOT NULL,
    "actor_user_id" UUID NOT NULL,
    "operation" VARCHAR(160) NOT NULL,
    "key" VARCHAR(200) NOT NULL,
    "request_hash" CHAR(64) NOT NULL,
    "response_status" INTEGER,
    "response_body" JSONB,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" TIMESTAMPTZ(6) NOT NULL,

    CONSTRAINT "idempotency_records_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "personal_links" (
    "id" UUID NOT NULL,
    "candidate_user_id" UUID NOT NULL,
    "label" VARCHAR(100) NOT NULL,
    "url" VARCHAR(2048) NOT NULL,

    CONSTRAINT "personal_links_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "users_firebase_uid_key" ON "users"("firebase_uid");

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE UNIQUE INDEX "candidate_profiles_avatar_file_id_key" ON "candidate_profiles"("avatar_file_id");

-- CreateIndex
CREATE UNIQUE INDEX "candidate_profiles_primary_cv_file_id_key" ON "candidate_profiles"("primary_cv_file_id");

-- CreateIndex
CREATE INDEX "educations_candidate_user_id_idx" ON "educations"("candidate_user_id");

-- CreateIndex
CREATE INDEX "experiences_candidate_user_id_idx" ON "experiences"("candidate_user_id");

-- CreateIndex
CREATE UNIQUE INDEX "skills_name_key" ON "skills"("name");

-- CreateIndex
CREATE UNIQUE INDEX "skills_normalized_name_key" ON "skills"("normalized_name");

-- CreateIndex
CREATE UNIQUE INDEX "stored_files_object_path_key" ON "stored_files"("object_path");

-- CreateIndex
CREATE INDEX "stored_files_owner_user_id_purpose_idx" ON "stored_files"("owner_user_id", "purpose");

-- CreateIndex
CREATE UNIQUE INDEX "companies_logo_file_id_key" ON "companies"("logo_file_id");

-- CreateIndex
CREATE UNIQUE INDEX "companies_cover_file_id_key" ON "companies"("cover_file_id");

-- CreateIndex
CREATE INDEX "recruiter_companies_company_id_ended_at_idx" ON "recruiter_companies"("company_id", "ended_at");

-- CreateIndex
CREATE INDEX "recruiter_companies_recruiter_user_id_ended_at_idx" ON "recruiter_companies"("recruiter_user_id", "ended_at");

-- CreateIndex
CREATE INDEX "jobs_status_moderation_status_application_deadline_idx" ON "jobs"("status", "moderation_status", "application_deadline");

-- CreateIndex
CREATE INDEX "jobs_company_id_created_at_idx" ON "jobs"("company_id", "created_at");

-- CreateIndex
CREATE INDEX "job_status_history_job_id_occurred_at_idx" ON "job_status_history"("job_id", "occurred_at");

-- CreateIndex
CREATE INDEX "job_moderation_history_job_id_occurred_at_idx" ON "job_moderation_history"("job_id", "occurred_at");

-- CreateIndex
CREATE INDEX "saved_jobs_candidate_user_id_created_at_idx" ON "saved_jobs"("candidate_user_id", "created_at");

-- CreateIndex
CREATE INDEX "applications_job_id_status_submitted_at_idx" ON "applications"("job_id", "status", "submitted_at");

-- CreateIndex
CREATE INDEX "applications_candidate_user_id_submitted_at_idx" ON "applications"("candidate_user_id", "submitted_at");

-- CreateIndex
CREATE UNIQUE INDEX "applications_candidate_user_id_job_id_key" ON "applications"("candidate_user_id", "job_id");

-- CreateIndex
CREATE UNIQUE INDEX "application_snapshots_application_id_key" ON "application_snapshots"("application_id");

-- CreateIndex
CREATE UNIQUE INDEX "application_snapshots_stored_file_id_key" ON "application_snapshots"("stored_file_id");

-- CreateIndex
CREATE UNIQUE INDEX "application_consent_records_application_id_key" ON "application_consent_records"("application_id");

-- CreateIndex
CREATE INDEX "application_status_history_application_id_occurred_at_idx" ON "application_status_history"("application_id", "occurred_at");

-- CreateIndex
CREATE INDEX "interviews_application_id_status_idx" ON "interviews"("application_id", "status");

-- CreateIndex
CREATE INDEX "interviews_scheduled_start_scheduled_end_status_idx" ON "interviews"("scheduled_start", "scheduled_end", "status");

-- CreateIndex
CREATE INDEX "interview_history_application_id_round_occurred_at_idx" ON "interview_history"("application_id", "round", "occurred_at");

-- CreateIndex
CREATE INDEX "interview_history_interview_id_occurred_at_idx" ON "interview_history"("interview_id", "occurred_at");

-- CreateIndex
CREATE UNIQUE INDEX "interview_evaluations_interview_id_key" ON "interview_evaluations"("interview_id");

-- CreateIndex
CREATE INDEX "interview_internal_notes_interview_id_created_at_idx" ON "interview_internal_notes"("interview_id", "created_at");

-- CreateIndex
CREATE UNIQUE INDEX "interview_internal_notes_note_id_version_key" ON "interview_internal_notes"("note_id", "version");

-- CreateIndex
CREATE UNIQUE INDEX "conversations_application_id_key" ON "conversations"("application_id");

-- CreateIndex
CREATE INDEX "conversations_candidate_user_id_updated_at_idx" ON "conversations"("candidate_user_id", "updated_at");

-- CreateIndex
CREATE UNIQUE INDEX "conversations_candidate_user_id_job_id_key" ON "conversations"("candidate_user_id", "job_id");

-- CreateIndex
CREATE INDEX "chat_messages_conversation_id_created_at_id_idx" ON "chat_messages"("conversation_id", "created_at", "id");

-- CreateIndex
CREATE UNIQUE INDEX "chat_messages_sender_user_id_client_idempotency_key_key" ON "chat_messages"("sender_user_id", "client_idempotency_key");

-- CreateIndex
CREATE INDEX "notifications_user_id_created_at_idx" ON "notifications"("user_id", "created_at");

-- CreateIndex
CREATE UNIQUE INDEX "device_tokens_token_key" ON "device_tokens"("token");

-- CreateIndex
CREATE UNIQUE INDEX "device_tokens_token_hash_key" ON "device_tokens"("token_hash");

-- CreateIndex
CREATE INDEX "device_tokens_user_id_revoked_at_idx" ON "device_tokens"("user_id", "revoked_at");

-- CreateIndex
CREATE INDEX "job_reports_status_created_at_idx" ON "job_reports"("status", "created_at");

-- CreateIndex
CREATE INDEX "job_reports_candidate_user_id_job_id_idx" ON "job_reports"("candidate_user_id", "job_id");

-- CreateIndex
CREATE UNIQUE INDEX "report_evidence_stored_file_id_key" ON "report_evidence"("stored_file_id");

-- CreateIndex
CREATE INDEX "report_evidence_report_id_idx" ON "report_evidence"("report_id");

-- CreateIndex
CREATE INDEX "moderation_actions_report_id_created_at_idx" ON "moderation_actions"("report_id", "created_at");

-- CreateIndex
CREATE INDEX "job_report_history_report_id_occurred_at_idx" ON "job_report_history"("report_id", "occurred_at");

-- CreateIndex
CREATE INDEX "admin_permissions_admin_user_id_code_revoked_at_idx" ON "admin_permissions"("admin_user_id", "code", "revoked_at");

-- CreateIndex
CREATE INDEX "account_status_history_user_id_occurred_at_idx" ON "account_status_history"("user_id", "occurred_at");

-- CreateIndex
CREATE INDEX "audit_logs_actor_user_id_created_at_idx" ON "audit_logs"("actor_user_id", "created_at");

-- CreateIndex
CREATE INDEX "audit_logs_resource_type_resource_id_created_at_idx" ON "audit_logs"("resource_type", "resource_id", "created_at");

-- CreateIndex
CREATE INDEX "otp_challenges_email_purpose_issued_at_idx" ON "otp_challenges"("email", "purpose", "issued_at");

-- CreateIndex
CREATE INDEX "otp_challenges_expires_at_consumed_at_invalidated_at_idx" ON "otp_challenges"("expires_at", "consumed_at", "invalidated_at");

-- CreateIndex
CREATE INDEX "outbox_events_delivered_at_available_at_idx" ON "outbox_events"("delivered_at", "available_at");

-- CreateIndex
CREATE INDEX "idempotency_records_expires_at_idx" ON "idempotency_records"("expires_at");

-- CreateIndex
CREATE UNIQUE INDEX "idempotency_records_actor_user_id_operation_key_key" ON "idempotency_records"("actor_user_id", "operation", "key");

-- CreateIndex
CREATE INDEX "personal_links_candidate_user_id_idx" ON "personal_links"("candidate_user_id");

-- AddForeignKey
ALTER TABLE "candidate_profiles" ADD CONSTRAINT "candidate_profiles_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "candidate_profiles" ADD CONSTRAINT "candidate_profiles_avatar_file_id_fkey" FOREIGN KEY ("avatar_file_id") REFERENCES "stored_files"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "candidate_profiles" ADD CONSTRAINT "candidate_profiles_primary_cv_file_id_fkey" FOREIGN KEY ("primary_cv_file_id") REFERENCES "stored_files"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "educations" ADD CONSTRAINT "educations_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "candidate_profiles"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "experiences" ADD CONSTRAINT "experiences_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "candidate_profiles"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "candidate_skills" ADD CONSTRAINT "candidate_skills_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "candidate_profiles"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "candidate_skills" ADD CONSTRAINT "candidate_skills_skill_id_fkey" FOREIGN KEY ("skill_id") REFERENCES "skills"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "stored_files" ADD CONSTRAINT "stored_files_owner_user_id_fkey" FOREIGN KEY ("owner_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "companies" ADD CONSTRAINT "companies_logo_file_id_fkey" FOREIGN KEY ("logo_file_id") REFERENCES "stored_files"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "companies" ADD CONSTRAINT "companies_cover_file_id_fkey" FOREIGN KEY ("cover_file_id") REFERENCES "stored_files"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "recruiter_companies" ADD CONSTRAINT "recruiter_companies_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "recruiter_companies" ADD CONSTRAINT "recruiter_companies_recruiter_user_id_fkey" FOREIGN KEY ("recruiter_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "jobs" ADD CONSTRAINT "jobs_company_id_fkey" FOREIGN KEY ("company_id") REFERENCES "companies"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "job_status_history" ADD CONSTRAINT "job_status_history_job_id_fkey" FOREIGN KEY ("job_id") REFERENCES "jobs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "job_moderation_history" ADD CONSTRAINT "job_moderation_history_job_id_fkey" FOREIGN KEY ("job_id") REFERENCES "jobs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "job_skills" ADD CONSTRAINT "job_skills_job_id_fkey" FOREIGN KEY ("job_id") REFERENCES "jobs"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "job_skills" ADD CONSTRAINT "job_skills_skill_id_fkey" FOREIGN KEY ("skill_id") REFERENCES "skills"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "saved_jobs" ADD CONSTRAINT "saved_jobs_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "saved_jobs" ADD CONSTRAINT "saved_jobs_job_id_fkey" FOREIGN KEY ("job_id") REFERENCES "jobs"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "applications" ADD CONSTRAINT "applications_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "applications" ADD CONSTRAINT "applications_job_id_fkey" FOREIGN KEY ("job_id") REFERENCES "jobs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "application_snapshots" ADD CONSTRAINT "application_snapshots_application_id_fkey" FOREIGN KEY ("application_id") REFERENCES "applications"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "application_snapshots" ADD CONSTRAINT "application_snapshots_stored_file_id_fkey" FOREIGN KEY ("stored_file_id") REFERENCES "stored_files"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "application_consent_records" ADD CONSTRAINT "application_consent_records_application_id_fkey" FOREIGN KEY ("application_id") REFERENCES "applications"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "application_status_history" ADD CONSTRAINT "application_status_history_application_id_fkey" FOREIGN KEY ("application_id") REFERENCES "applications"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "interviews" ADD CONSTRAINT "interviews_application_id_fkey" FOREIGN KEY ("application_id") REFERENCES "applications"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "interview_history" ADD CONSTRAINT "interview_history_interview_id_fkey" FOREIGN KEY ("interview_id") REFERENCES "interviews"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "interview_evaluations" ADD CONSTRAINT "interview_evaluations_interview_id_fkey" FOREIGN KEY ("interview_id") REFERENCES "interviews"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "interview_internal_notes" ADD CONSTRAINT "interview_internal_notes_interview_id_fkey" FOREIGN KEY ("interview_id") REFERENCES "interviews"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "conversations" ADD CONSTRAINT "conversations_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "conversations" ADD CONSTRAINT "conversations_job_id_fkey" FOREIGN KEY ("job_id") REFERENCES "jobs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "conversations" ADD CONSTRAINT "conversations_application_id_fkey" FOREIGN KEY ("application_id") REFERENCES "applications"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "chat_messages" ADD CONSTRAINT "chat_messages_conversation_id_fkey" FOREIGN KEY ("conversation_id") REFERENCES "conversations"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "chat_messages" ADD CONSTRAINT "chat_messages_sender_user_id_fkey" FOREIGN KEY ("sender_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "conversation_read_states" ADD CONSTRAINT "conversation_read_states_conversation_id_fkey" FOREIGN KEY ("conversation_id") REFERENCES "conversations"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "conversation_read_states" ADD CONSTRAINT "conversation_read_states_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "conversation_read_states" ADD CONSTRAINT "conversation_read_states_last_read_message_id_fkey" FOREIGN KEY ("last_read_message_id") REFERENCES "chat_messages"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notifications" ADD CONSTRAINT "notifications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "notification_preferences" ADD CONSTRAINT "notification_preferences_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "device_tokens" ADD CONSTRAINT "device_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "job_reports" ADD CONSTRAINT "job_reports_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "job_reports" ADD CONSTRAINT "job_reports_job_id_fkey" FOREIGN KEY ("job_id") REFERENCES "jobs"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "report_evidence" ADD CONSTRAINT "report_evidence_report_id_fkey" FOREIGN KEY ("report_id") REFERENCES "job_reports"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "report_evidence" ADD CONSTRAINT "report_evidence_stored_file_id_fkey" FOREIGN KEY ("stored_file_id") REFERENCES "stored_files"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "moderation_actions" ADD CONSTRAINT "moderation_actions_report_id_fkey" FOREIGN KEY ("report_id") REFERENCES "job_reports"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "job_report_history" ADD CONSTRAINT "job_report_history_report_id_fkey" FOREIGN KEY ("report_id") REFERENCES "job_reports"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "admin_permissions" ADD CONSTRAINT "admin_permissions_admin_user_id_fkey" FOREIGN KEY ("admin_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "account_status_history" ADD CONSTRAINT "account_status_history_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "audit_logs" ADD CONSTRAINT "audit_logs_actor_user_id_fkey" FOREIGN KEY ("actor_user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "personal_links" ADD CONSTRAINT "personal_links_candidate_user_id_fkey" FOREIGN KEY ("candidate_user_id") REFERENCES "candidate_profiles"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;

-- Baseline invariants not expressible in Prisma schema language.
CREATE UNIQUE INDEX "recruiter_companies_one_current_manager"
  ON "recruiter_companies" ("company_id") WHERE "ended_at" IS NULL;

CREATE UNIQUE INDEX "interviews_one_active_per_application"
  ON "interviews" ("application_id")
  WHERE "status" IN ('PENDING_CONFIRMATION', 'CONFIRMED', 'RESCHEDULE_REQUESTED');

CREATE UNIQUE INDEX "job_reports_one_open_per_candidate_job"
  ON "job_reports" ("candidate_user_id", "job_id")
  WHERE "status" IN ('SUBMITTED', 'REVIEWING');

ALTER TABLE "jobs"
  ADD CONSTRAINT "jobs_salary_bounds_valid"
  CHECK ("salary_minimum" IS NULL OR "salary_maximum" IS NULL OR "salary_minimum" <= "salary_maximum");

ALTER TABLE "interviews"
  ADD CONSTRAINT "interviews_positive_interval"
  CHECK ("scheduled_end" > "scheduled_start"),
  ADD CONSTRAINT "interviews_proposed_interval_pair"
  CHECK (("proposed_start" IS NULL AND "proposed_end" IS NULL) OR
         ("proposed_start" IS NOT NULL AND "proposed_end" IS NOT NULL AND "proposed_end" > "proposed_start")),
  ADD CONSTRAINT "interviews_positive_round" CHECK ("round" > 0);

ALTER TABLE "interview_history"
  ADD CONSTRAINT "interview_history_positive_round" CHECK ("round" > 0);

ALTER TABLE "interview_evaluations"
  ADD CONSTRAINT "evaluation_professional_knowledge_range" CHECK ("professional_knowledge_skills" BETWEEN 1 AND 5),
  ADD CONSTRAINT "evaluation_communication_range" CHECK ("communication_skills" BETWEEN 1 AND 5),
  ADD CONSTRAINT "evaluation_problem_solving_range" CHECK ("problem_solving" BETWEEN 1 AND 5),
  ADD CONSTRAINT "evaluation_attitude_range" CHECK ("attitude_professionalism" BETWEEN 1 AND 5),
  ADD CONSTRAINT "evaluation_position_fit_range" CHECK ("position_fit" BETWEEN 1 AND 5),
  ADD CONSTRAINT "evaluation_mean_matches_scores" CHECK (
    "mean_score" = round(("professional_knowledge_skills" + "communication_skills" + "problem_solving" + "attitude_professionalism" + "position_fit")::numeric / 5, 2)
  );

ALTER TABLE "stored_files"
  ADD CONSTRAINT "stored_files_positive_size" CHECK ("byte_size" > 0);

CREATE FUNCTION "interngo_reject_mutation"() RETURNS trigger AS $$
BEGIN
  RAISE EXCEPTION 'append-only record cannot be changed' USING ERRCODE = '55000';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER "application_snapshots_are_immutable"
  BEFORE UPDATE OR DELETE ON "application_snapshots"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "interview_evaluations_are_immutable"
  BEFORE UPDATE OR DELETE ON "interview_evaluations"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "job_status_history_is_append_only"
  BEFORE UPDATE OR DELETE ON "job_status_history"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "job_moderation_history_is_append_only"
  BEFORE UPDATE OR DELETE ON "job_moderation_history"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "application_status_history_is_append_only"
  BEFORE UPDATE OR DELETE ON "application_status_history"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "interview_history_is_append_only"
  BEFORE UPDATE OR DELETE ON "interview_history"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "job_report_history_is_append_only"
  BEFORE UPDATE OR DELETE ON "job_report_history"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "account_status_history_is_append_only"
  BEFORE UPDATE OR DELETE ON "account_status_history"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();
CREATE TRIGGER "audit_logs_are_append_only"
  BEFORE UPDATE OR DELETE ON "audit_logs"
  FOR EACH ROW EXECUTE FUNCTION "interngo_reject_mutation"();

CREATE FUNCTION "interngo_require_resolved_report_action"() RETURNS trigger AS $$
BEGIN
  IF NEW."status" = 'RESOLVED' AND NOT EXISTS (
    SELECT 1 FROM "moderation_actions" WHERE "report_id" = NEW."id"
  ) THEN
    RAISE EXCEPTION 'RESOLVED job report requires a moderation action' USING ERRCODE = '23514';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER "resolved_report_requires_action"
  AFTER INSERT OR UPDATE OF "status" ON "job_reports"
  DEFERRABLE INITIALLY DEFERRED
  FOR EACH ROW WHEN (NEW."status" = 'RESOLVED')
  EXECUTE FUNCTION "interngo_require_resolved_report_action"();

CREATE UNIQUE INDEX "admin_permissions_one_active_grant_per_code"
  ON "admin_permissions"("admin_user_id", "code")
  WHERE "revoked_at" IS NULL;
