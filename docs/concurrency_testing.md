# Concurrent Financial Transaction Testing

## Testing Environment

- DBMS: PostgreSQL 18.6
- Database: shopkeeper_concurrency_test
- Isolation level: READ COMMITTED
- Connections: Two independent PostgreSQL sessions

## Test 1: Loan Repayment

Original loan: TZS 25,000
Previous repayments: TZS 18,750
Session A repayment: TZS 6,250
Session B attempted repayment: TZS 1

Session A committed successfully.
Session B rejected the overpayment.

Final outstanding balance: TZS 0
Payment status: PAID

Financial integrity result: PASS

## Test 2: Credit Repayment

Original credit: TZS 12,200
Previous repayments: TZS 6,100
Session A repayment: TZS 6,100
Session B attempted repayment: TZS 1

Session A committed successfully.
Session B rejected the overpayment.

Final outstanding balance: TZS 0
Payment status: PAID

Financial integrity result: PASS

## Database Concepts Demonstrated

- Transaction management
- COMMIT and ROLLBACK
- Transaction isolation
- Financial integrity constraints
- Automatic database triggers
- Independent database sessions
- ACID properties

## Testing Limitations

Both overpayment prevention scenarios passed.
Row-lock waiting duration was not independently recorded.
Tenant authorization requires separate security testing.

## Conclusion

PostgreSQL successfully prevented repayments from
exceeding the original credit and loan amounts.
