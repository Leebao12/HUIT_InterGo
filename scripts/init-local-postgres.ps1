$ErrorActionPreference = 'Stop'
$pgBin = 'C:\Program Files\PostgreSQL\17\bin'
$psql = Join-Path $pgBin 'psql.exe'
$createdb = Join-Path $pgBin 'createdb.exe'
if (-not (Test-Path -LiteralPath $psql)) {
    throw 'PostgreSQL 17 command-line tools were not found. Install PostgreSQL 17 or use database/docker-compose.yml.'
}

$service = Get-Service -Name 'postgresql-x64-17' -ErrorAction SilentlyContinue
if ($service -and $service.Status -ne 'Running') { Start-Service -Name $service.Name }

$securePassword = Read-Host 'Enter the PostgreSQL postgres-superuser password' -AsSecureString
$pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
try {
    $env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    $roleSql = @'
DO $body$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'interngo') THEN
    CREATE ROLE interngo LOGIN PASSWORD 'interngo_dev_only';
  END IF;
END
$body$;
ALTER ROLE interngo LOGIN PASSWORD 'interngo_dev_only';
'@
    & $psql -h 127.0.0.1 -U postgres -d postgres -v ON_ERROR_STOP=1 -c $roleSql
    if ($LASTEXITCODE -ne 0) { throw 'Could not prepare the local interngo database role.' }

    $databaseExists = & $psql -h 127.0.0.1 -U postgres -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = 'interngo';"
    if ($LASTEXITCODE -ne 0) { throw 'Could not inspect local PostgreSQL databases.' }
    if (-not $databaseExists) {
        & $createdb -h 127.0.0.1 -U postgres -O interngo interngo
        if ($LASTEXITCODE -ne 0) { throw 'Could not create the local interngo database.' }
    } else {
        & $psql -h 127.0.0.1 -U postgres -d postgres -v ON_ERROR_STOP=1 -c 'ALTER DATABASE interngo OWNER TO interngo;'
        if ($LASTEXITCODE -ne 0) { throw 'Could not set the local interngo database owner.' }
    }

    $env:PGPASSWORD = 'interngo_dev_only'
    & $psql -h 127.0.0.1 -U interngo -d interngo -v ON_ERROR_STOP=1 -c 'SELECT current_database(), current_user;'
    if ($LASTEXITCODE -ne 0) { throw 'The local interngo database role could not connect.' }
    Write-Output 'Local PostgreSQL role and database are ready. The application role does not have CREATEDB.'
}
finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
    Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
}
