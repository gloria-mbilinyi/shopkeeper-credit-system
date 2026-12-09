# Database Performance Comparison

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot

$beforeFile = Join-Path $root "docs/performance_before.txt"
$afterFile = Join-Path $root "docs/performance_after.txt"

if (!(Test-Path $beforeFile) -or !(Test-Path $afterFile)) {
    throw "Performance benchmark files are missing."
}

$pattern = 'Execution Time:\s+([0-9.]+)\s+ms'

$before = [regex]::Matches(
    (Get-Content $beforeFile -Raw),
    $pattern
)

$after = [regex]::Matches(
    (Get-Content $afterFile -Raw),
    $pattern
)

$queries = @(
    "Credit due date search",
    "Loan due date search",
    "Customer loan history",
    "Credit sale items",
    "Loan repayment history",
    "Low stock products",
    "Mobile money reference search",
    "Tenant financial dashboard"
)

if ($before.Count -ne $queries.Count -or
    $after.Count -ne $queries.Count) {
    throw "Incomplete benchmark results."
}

$culture = [System.Globalization.CultureInfo]::InvariantCulture

$results = for ($i = 0; $i -lt $queries.Count; $i++) {

    $old = [double]::Parse(
        $before[$i].Groups[1].Value,
        $culture
    )

    $new = [double]::Parse(
        $after[$i].Groups[1].Value,
        $culture
    )

    $improvement = if ($old -gt 0) {

        [math]::Round(
            (($old - $new) / $old) * 100,
            2
        )

    } else {
        $null
    }

    $status = if ($new -lt $old) {
        "Faster"
    } elseif ($new -gt $old) {
        "Slower"
    } else {
        "Unchanged"
    }

    [PSCustomObject]@{
        Query = $queries[$i]
        Before_ms = $old
        After_ms = $new
        Improvement_Percent = $improvement
        Status = $status
    }
}

$results | Format-Table -AutoSize

$csvPath = Join-Path $root "docs/performance_comparison.csv"

$results | Export-Csv $csvPath -NoTypeInformation

Write-Host "`nPERFORMANCE COMPARISON SUMMARY"

Write-Host "Queries tested: $($results.Count)"

Write-Host "Faster: $(@($results | Where-Object Status -eq 'Faster').Count)"

Write-Host "Slower: $(@($results | Where-Object Status -eq 'Slower').Count)"

Write-Host "Unchanged: $(@($results | Where-Object Status -eq 'Unchanged').Count)"

Write-Host "Results saved to performance_comparison.csv"

