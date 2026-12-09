# Large-Scale Database Performance Testing

## Objective

Evaluate database query performance using a larger
synthetic dataset in an isolated test database.

## Test Environment

Database: shopkeeper_scale_test

## Synthetic Dataset

- 10 tenants
- 10 users
- 10,000 customers
- 1,000 products
- 10,000 credit sales
- 10,000 credit sale items
- 10,000 loans
- 10,000 credit payments
- 10,000 loan payments

Target: 61,020 business records, excluding audit logs.

## Methodology

Five queries were measured five times before and
five times after additional indexing.

Total recorded measurements: 50.

Median execution times are used for comparison.

## Actual Performance Results

| Query | Before (ms) | After (ms) | Improvement (%) | Speedup |
| --- | ---: | ---: | ---: | ---: |
| Loan deadline search | 0.566 | 0.046 | 91.87 | 12.3 |
| Customer loan history | 0.147 | 0.014 | 90.48 | 10.5 |
| Credit sale items | 0.504 | 0.015 | 97.02 | 33.6 |
| Low stock products | 0.109 | 0.012 | 88.99 | 9.08 |
| Mobile money reference search | 0.228 | 0.018 | 92.11 | 12.67 |

## Data Integrity

All six main database data validation tests passed
after the large-scale benchmark.

## Limitations

The dataset is synthetic and does not represent
real production usage.

Mobile money payments are concentrated in two tenants.

The benchmark uses the administrative database role
and does not measure runtime RLS overhead.

Concurrent application workloads were not measured.

## Evidence

- scale_before.txt
- scale_after.txt
- scale_comparison.csv

