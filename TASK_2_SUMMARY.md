# Task 2 — Domain model and local storage

Implemented Swift Codable domain structures and UserDefaults storage/repositories, plus Kotlin domain structures and SharedPreferences JSON storage/repositories. Includes bounds/type validation, parameter-overlay merge, vehicle associations, and test source files.

## Verified

Run `bash demo_task2.sh` from the repository root. This compiles the actual Swift DomainModels.swift and LocalStorage.swift (not copies or mocks), creates a profile in an isolated UserDefaults suite, reopens storage, reloads, modifies, saves, verifies one updated profile, verifies merge behavior, and verifies rejection of an out-of-bounds value. The suite is cleaned afterward.

`swiftc -typecheck` passed for these two Swift source files; one unused-variable warning remains.

## Limitations / integration work

- XCTest/JUnit suites have not been executed. Android storage tests currently include placeholder assertions, not actual persistence round trips.
- No Kotlin compiler or Gradle executable was found on PATH during verification.
- Existing scaffold network files still define Parameter/Profile, and another task introduced Vehicle.swift; these collide with the new Swift types when combined. Reconcile shared models across concurrently implemented tasks before full app compilation.
- Default parameter catalog bounds are illustrative, not verified firmware constraints. Do not use them for hardware safety decisions.
- Merge persistence currently bypasses repository validation; numeric validation needs non-finite-value rejection.
- Vehicle/profile relationships need transactional reconciliation on reassignment/deletion.
- SharedPreferences currently uses apply and returns empty arrays on malformed JSON; harden durability/error reporting before release.
- UI integration remains outstanding.

## Repository note

Commit d37e0e3 accidentally captured other concurrent agents' unstaged files through git add -A. Do not treat all files in that commit as task 2 work. Subsequent demo fixes remain in the working tree. No history rewrite was attempted.
