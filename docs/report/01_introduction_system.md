# 1. Introduction and System Description

> Responsible: Member 1 (Oula EL-LAABI)
> Related: section 3 (database design), section 4 (classification), section 7 (roles)

## 1.1 Purpose of the project

This report documents the security assessment of a **Library Management System**, a database-backed web application built for the Database Security course. The aim is not to build a feature-rich product but to apply, and prove, a full database-security process on a realistic system: design, build, attack, secure, monitor, recover, harden and investigate. The user interface is intentionally simple; the focus is on the database and its protection.

## 1.2 The organization and the system

The system supports the daily operations of a public library:

- managing the **catalogue** (titles) and the **physical copies** on the shelves;
- registering **members** and keeping their contact details;
- recording **loans** and **returns**, and handling **reservations**;
- issuing, collecting and waiving **fines**, and recording **payments**.

It is a PHP + MySQL application running on the course lab VM (Ubuntu 24.04, MySQL 8.0). The database, `library_db`, has **9 related tables** (see section 3). The current test dataset contains 22 user accounts, 6 staff, 20 members, 30 books, 57 copies, 64 loans, 7 reservations, 17 fines and 9 payments.

## 1.3 Users and roles

The system has five business roles, plus one technical role used only during login. Each role matches a real job and the data it owns (section 4.3, section 7.1):

| Role | Who | Main activity |
|---|---|---|
| Administrator | System/HR administrator | Manage accounts and staff records |
| Librarian | Desk staff | Catalogue, copies, loans, returns, reservations, member registration |
| Accountant | Finance | Fines and payments; read salaries |
| Auditor | Internal control | Read-only review of loans, fines, payments |
| Member | Library member | Search the catalogue; see own loans, reservations and fines; reserve a book |
| (login process) | Authentication only | Verify a password and update the failed-attempt counter |

## 1.4 Sensitive information

The system holds data that requires real protection (detailed in section 4): password hashes, members' national ID numbers (CIN), addresses and contact details, payment-card data, staff salaries, and the lending history that reveals what each person reads. Moroccan Law 09-08 on the protection of personal data (CNDP) applies to the member and staff personal data.

## 1.5 Scope and structure of the report

The project is organised in ten phases, each with code, SQL scripts and evidence in the repository:

| Phase | Topic | Report section |
|---|---|---|
| P1 | Database design and security analysis | 3, 4 |
| P2 | Users, authentication model and RBAC | 7, 8 |
| P3 | Authentication | 6 |
| P4 | Controlled vulnerability analysis | 9 |
| P5 | SQL injection prevention | 10 |
| P6 | Sensitive data protection | 11 |
| P7 | Auditing and monitoring | 12 |
| P8 | Backup and recovery | 13 |
| P9 | Hardening | 14 |
| P10 | Security incident investigation | 15 |

A cross-cutting design decision underpins the whole system: the application uses **one MySQL account per role**, so that least privilege is enforced by the database itself and not only by the PHP code (section 2.3, section 7.2). The remaining sections cover the final assessment (16), recommendations and conclusion (17), and references and appendices (18).
