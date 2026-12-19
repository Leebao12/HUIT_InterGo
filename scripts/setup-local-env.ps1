$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $repoRoot '.env'

if (Test-Path -LiteralPath $envPath) {
    Write-Output 'The ignored .env already exists; leaving it unchanged.'
    exit 0
}

$bytes = New-Object byte[] 32
[System.Security.Cryptography.RandomNumberGenerator]::Fill($bytes)
$otpSecret = [Convert]::ToHexString($bytes)
$catalogs = @{
    jobTypes = @(@{ key = 'INTERNSHIP'; label = 'Internship (development example)' })
    workModes = @(
        @{ key = 'ONSITE'; label = 'On-site (development example)' },
        @{ key = 'HYBRID'; label = 'Hybrid (development example)' },
        @{ key = 'REMOTE'; label = 'Remote (development example)' }
    )
    industries = @(@{ key = 'TECH'; label = 'Technology (development example)' })
    educationLevels = @(@{ key = 'BACHELOR'; label = 'Bachelor (development example)' })
    salaryPeriods = @()
    interviewModes = @(
        @{ key = 'ONLINE'; label = 'Online (development example)' },
        @{ key = 'IN_PERSON'; label = 'In person (development example)' }
    )
} | ConvertTo-Json -Depth 5 -Compress

$content = @"
NODE_ENV=development
PORT=4000
LOG_LEVEL=info
CORS_ORIGINS=http://localhost:3000
DATABASE_URL=postgresql://interngo:interngo_dev_only@127.0.0.1:5432/interngo?schema=public
CATALOGS_JSON='$catalogs'
JOB_EDITABLE_STATUSES=DRAFT
RECOMMENDATION_LOCATION_MATCH_MODE=CONTAINS_INSENSITIVE
FIREBASE_PROJECT_ID=demo-interngo
FIREBASE_STORAGE_BUCKET=demo-interngo.appspot.com
FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
FIREBASE_STORAGE_EMULATOR_HOST=127.0.0.1:9199
OTP_HMAC_SECRET=$otpSecret
APPLICATION_CONSENT_MODE=REQUIRED
APPLICATION_CONSENT_TEXT_VERSION=DEVELOPMENT_UNAPPROVED
COMPANY_IMAGE_MAX_BYTES=5242880
EVIDENCE_MAX_FILES=3
EVIDENCE_MAX_BYTES=5242880
DEMO_CANDIDATE_EMAIL=candidate@interngo.dev
DEMO_CANDIDATE_PASSWORD=Candidate123!
DEMO_RECRUITER_EMAIL=recruiter@interngo.dev
DEMO_RECRUITER_PASSWORD=Recruiter123!
DEMO_ADMIN_EMAIL=admin@interngo.dev
DEMO_ADMIN_PASSWORD=Admin123!
"@

Set-Content -LiteralPath $envPath -Value $content.Trim() -Encoding utf8
Write-Output 'Created ignored local development .env with a random OTP HMAC secret and development-only catalogs.'
