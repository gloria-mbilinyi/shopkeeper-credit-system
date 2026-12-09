# Large Scale Performance Comparison

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot

$pattern = 'Execution Time:\s+([0-9.]+)\s+ms'

$before = [regex]::Matches(
    (Get-Content "$root/docs/scale_before.txt" -Raw),
    $pattern
)

$after = [regex]::Matches(
    (Get-Content "$root/docs/scale_after.txt" -Raw),
    $pattern
)

if ($before.Count -ne 25 -or $after.Count -ne 25) {
    throw "Expected 25 measurements in each benchmark file."
}

$queries = @(
    "Loan deadline search",
    "Customer loan history",
    "Credit sale items",
    "Low stock products",
    "Mobile money reference search"
)

$culture = [System.Globalization.CultureInfo]::InvariantCulture

$results = for ($q = 0; $q -lt 5; $q++) {

    $oldTimes = @(
        for ($run = 0; $run -lt 5; $run++) {

            $i = ($run * 5) + $q

            [double]::Parse(
                $before[$i].Groups[1].Value,
                $culture
            )
        }
    )

    $newTimes = @(
        for ($run = 0; $run -lt 5; $run++) {

            $i = ($run * 5) + $q

            [double]::Parse(
                $after[$i].Groups[1].Value,
                $culture
            )
        }
    )

    $oldMedian = ($oldTimes | Sort-Object)[2]

    $newMedian = ($newTimes | Sort-Object)[2]

    $improvement = if ($oldMedian -gt 0) {

        [math]::Round(
            (($oldMedian - $newMedian) / $oldMedian) * 100,
            2
        )

    } else {
        $null
    }

    $speedup = if ($newMedian -gt 0) {
        [math]::Round($oldMedian / $newMedian, 2)
    } else {
        $null
    }

    [PSCustomObject]@{
        Query = $queries[$q]
        Before_Median_ms = $oldMedian
        After_Median_ms = $newMedian
        Improvement_Percent = $improvement
        Speedup = $speedup
    }
}

$results | Format-Table -AutoSize

$results | Export-Csv `
    "$root/docs/scale_comparison.csv" `
    -NoTypeInformation

Write-Host "`nLARGE SCALE PERFORMANCE SUMMARY"

Write-Host "Queries tested: 5"
Write-Host "Measurements before indexing: 25"
Write-Host "Measurements after indexing: 25"
Write-Host "Total measurements: 50"

Write-Host "LARGE SCALE COMPARISON COMPLETED" `
    -ForegroundColor Green

