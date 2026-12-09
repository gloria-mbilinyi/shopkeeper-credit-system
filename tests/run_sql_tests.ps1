# PostgreSQL Regression Test Runner

$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $PSScriptRoot

$testFiles = @(
    "test_product_constraints.sql",
    "test_financial_constraints.sql",
    "test_seed_integrity.sql",
    "test_views_functions.sql",
    "test_procedures.sql",
    "test_trigger_smoke.sql",
    "test_triggers.sql",
    "test_secure_api.sql",
    "test_audit_actor.sql",
    "test_tenant_isolation.sql",
    "test_security.sql"
)

$passed = 0

Push-Location $projectRoot

try {

    foreach ($test in $testFiles) {

        $file = Join-Path "tests" $test

        if (-not (Test-Path $file)) {
            throw "Missing test file: $file"
        }

        Write-Host "`nRunning $test" -ForegroundColor Cyan

        psql -U postgres `
            -d shopkeeper_credit_db `
            -v ON_ERROR_STOP=1 `
            -f $file

        if ($LASTEXITCODE -ne 0) {
            throw "FAILED: $test"
        }

        $passed++

        Write-Host "PASSED: $test" -ForegroundColor Green
    }

    Write-Host "`nREGRESSION TEST SUMMARY"
    Write-Host "Total test files: $($testFiles.Count)"
    Write-Host "Passed: $passed"
    Write-Host "Failed: 0"

    Write-Host "ALL REGRESSION TESTS PASSED" `
        -ForegroundColor Green

}
finally {
    Pop-Location
}

