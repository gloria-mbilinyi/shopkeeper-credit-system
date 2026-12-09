# Database Backup and Recovery

## Objective

Protect database records against accidental data loss,
database corruption and system failure.

## Backup Strategy

The system uses PostgreSQL pg_dump with the custom
archive format.

Backup files are stored outside the Git repository.

Timestamp-based filenames prevent accidental
overwriting of previous backups.

## Recovery Strategy

The backup is restored into a separate database
using pg_restore.

Object ownership and privileges are preserved.

The original database is not overwritten.

## Verification

Recovery verification compares table counts and
financial aggregates between the source and restored
databases.

Eight SQL test files validate database integrity,
business logic, triggers and security configuration.

Actual execution results are recorded in
backup_recovery_results.txt.

## Limitations

Database backups do not include PostgreSQL cluster-wide
roles and role passwords.

Required roles must already exist when restoring
to another PostgreSQL server.

Aggregate comparison is not a complete row-by-row
verification.

Local backups do not protect against loss of the
entire computer.

Production deployment requires protected offsite
backups and an appropriate backup retention policy.

