# Database Backup and Recovery

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot

$sourceDb = "shopkeeper_credit_db"

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss_fff"

$restoreDb = "shopkeeper_restore_$timestamp"

$backupDir = Join-Path $env:LOCALAPPDATA "ShopkeeperBackups"

New-Item -ItemType Directory `
    -Force $backupDir | Out-Null

$backupFile = Join-Path `
    $backupDir `
    "shopkeeper_$timestamp.backup"


# 1. Capture database verification summary

$verificationSql = @"
SELECT json_build_object(
    'tenants', (SELECT COUNT(*) FROM shopkeeper.tenants),
    'users', (SELECT COUNT(*) FROM shopkeeper.users),
    'customers', (SELECT COUNT(*) FROM shopkeeper.customers),
    'products', (SELECT COUNT(*) FROM shopkeeper.products),
    'credit_sales', (SELECT COUNT(*) FROM shopkeeper.credit_sales),
    'credit_sale_items', (SELECT COUNT(*) FROM shopkeeper.credit_sale_items),
    'loans', (SELECT COUNT(*) FROM shopkeeper.loans),
    'credit_payments', (SELECT COUNT(*) FROM shopkeeper.credit_payments),
    'loan_payments', (SELECT COUNT(*) FROM shopkeeper.loan_payments),
    'audit_logs', (SELECT COUNT(*) FROM shopkeeper.audit_logs),
    'total_credit', (SELECT SUM(total_credit) FROM shopkeeper.v_tenant_dashboard),
    'credit_paid', (SELECT SUM(credit_paid) FROM shopkeeper.v_tenant_dashboard),
    'total_loans', (SELECT SUM(total_loans) FROM shopkeeper.v_tenant_dashboard),
    'loan_paid', (SELECT SUM(loan_paid) FROM shopkeeper.v_tenant_dashboard),
    'outstanding', (SELECT SUM(total_outstanding) FROM shopkeeper.v_tenant_dashboard)
);
"@

Write-Host "Capturing source database summary"

$original = psql -X -U postgres `
    -d $sourceDb `
    -At `
    -v ON_ERROR_STOP=1 `
    -c $verificationSql

if ($LASTEXITCODE -ne 0) {
    throw "Source verification failed."
}


# 2. Create database backup

Write-Host "`nCreating database backup" `
    -ForegroundColor Cyan

pg_dump -U postgres `
    -d $sourceDb `
    -F c `
    -f $backupFile

if ($LASTEXITCODE -ne 0) {
    throw "Backup failed."
}

if (!(Test-Path $backupFile)) {
    throw "Backup file was not created."
}

$backupSize = (Get-Item $backupFile).Length

if ($backupSize -le 0) {
    throw "Backup file is empty."
}

Write-Host "BACKUP CREATED SUCCESSFULLY" `
    -ForegroundColor Green


# 3. Validate backup archive

pg_restore -l $backupFile | Out-Null

if ($LASTEXITCODE -ne 0) {
    throw "Invalid backup archive."
}

Write-Host "BACKUP ARCHIVE VERIFIED" `
    -ForegroundColor Green


# 4. Create separate recovery database

Write-Host "`nCreating recovery database: $restoreDb"

createdb -U postgres `
    -T template0 `
    $restoreDb

if ($LASTEXITCODE -ne 0) {
    throw "Recovery database creation failed."
}


# 5. Restrict recovery database access

psql -U postgres `
    -d postgres `
    -v ON_ERROR_STOP=1 `
    -c "REVOKE CONNECT, TEMPORARY ON DATABASE $restoreDb FROM PUBLIC; GRANT CONNECT ON DATABASE $restoreDb TO shopkeeper_app;"

if ($LASTEXITCODE -ne 0) {
    throw "Recovery database permission setup failed."
}


# 6. Restore backup

Write-Host "`nRestoring database backup"

pg_restore -U postgres `
    -d $restoreDb `
    --exit-on-error `
    --single-transaction `
    $backupFile

if ($LASTEXITCODE -ne 0) {
    throw "Database restore failed."
}

Write-Host "DATABASE RESTORE SUCCESSFUL" `
    -ForegroundColor Green


# 7. Compare restored data

$restored = psql -X -U postgres `
    -d $restoreDb `
    -At `
    -v ON_ERROR_STOP=1 `
    -c $verificationSql

if ($LASTEXITCODE -ne 0) {
    throw "Restored database verification failed."
}

$sourceAfter = psql -X -U postgres `
    -d $sourceDb `
    -At `
    -v ON_ERROR_STOP=1 `
    -c $verificationSql

if ($LASTEXITCODE -ne 0) {
    throw "Final source verification failed."
}

if (($original -join "") -cne ($sourceAfter -join "")) {
    throw "Source summary changed during backup testing."
}

if (($original -join "") -cne ($restored -join "")) {
    throw "Restored database summary does not match source."
}

Write-Host "SOURCE AND RESTORED SUMMARIES MATCH" `
    -ForegroundColor Green


# 8. Run recovery validation tests

$testFiles = @(
    "test_seed_integrity.sql",
    "test_views_functions.sql",
    "test_procedures.sql",
    "test_triggers.sql",
    "test_secure_api.sql",
    "test_audit_actor.sql",
    "test_tenant_isolation.sql",
    "test_security.sql"
)

$passed = 0

foreach ($test in $testFiles) {

    $testPath = Join-Path $root "tests/$test"

    Write-Host "`nTesting restored database: $test" `
        -ForegroundColor Cyan

    psql -U postgres `
        -d $restoreDb `
        -v ON_ERROR_STOP=1 `
        -f $testPath

    if ($LASTEXITCODE -ne 0) {
        throw "Recovery test failed: $test"
    }

    $passed++

}


# 9. Generate recovery evidence

$reportPath = Join-Path $root "docs/backup_recovery_results.txt"

@(
    "DATABASE BACKUP AND RECOVERY RESULTS"
    "Backup archive size: $backupSize bytes"
    "Archive validation: PASSED"
    "Database restoration: PASSED"
    "Source and restored summaries: MATCH"
    "Recovery test files: $($testFiles.Count)"
    "Passed test files: $passed"
    "Failed test files: 0"
) | Set-Content $reportPath -Encoding ASCII


Write-Host "`nBACKUP AND RECOVERY SUMMARY"

Write-Host "Backup location: $backupFile"

Write-Host "Recovery database: $restoreDb"

Write-Host "Backup size: $backupSize bytes"

Write-Host "Passed test files: $passed"

Write-Host "ALL BACKUP AND RECOVERY TESTS PASSED" `
    -ForegroundColor Green

