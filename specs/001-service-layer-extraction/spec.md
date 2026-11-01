# Feature Specification: Service Layer Extraction

**Feature Branch**: `001-service-layer-extraction`

**Created**: 2026-10-31

**Status**: Draft

**Input**: User description: "Extract business logic from the legacy user and session controllers into a dedicated modular service layer. Preserve all existing endpoint URLs, request/response payloads, HTTP status codes, and existing integration test behavior."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Existing API Consumers See No Change (Priority: P1)

An existing API consumer can continue using every current endpoint with the same URL,
method, request payload, response payload, and status code after the refactor.

**Why this priority**: Preserving the observable contract is the primary acceptance
condition; an internal refactor that changes behavior is not acceptable.

**Independent Test**: Run the existing integration test suite without modification and
compare the public API contract before and after the change.

**Acceptance Scenarios**:

1. **Given** an existing endpoint and a valid request, **When** it is called after the
   refactor, **Then** the URL, method, response body, headers, and status code are
   unchanged.
2. **Given** invalid input, a missing resource, or a conflict condition, **When** the
   endpoint is called, **Then** the same error status and error shape are returned.
3. **Given** the existing integration tests, **When** they run without modification,
   **Then** every test passes.

---

### User Story 2 - Maintainers Change Business Rules in One Place (Priority: P2)

A maintainer can locate and change a business rule in a dedicated service layer instead
of editing multiple HTTP handlers.

**Why this priority**: Centralization is the point of the refactor; moving code without
creating a clear, reusable service boundary delivers little lasting value.

**Independent Test**: Review the HTTP boundary for remaining business logic and call the
service modules directly without starting an HTTP server.

**Acceptance Scenarios**:

1. **Given** a business rule used by multiple endpoints, **When** the rule changes in
   the service layer, **Then** every affected endpoint reflects the change without
   editing its handler.
2. **Given** an HTTP handler after the refactor, **Then** it only validates input,
   delegates to a service, and maps results or errors to the response.
3. **Given** a service module, **Then** it accepts plain inputs and returns plain
   results without depending on HTTP request or response objects.

---

### User Story 3 - The Refactor Stays Safe and Reversible (Priority: P3)

A maintainer can verify the refactor with the existing quality gates, with no new
runtime dependencies, schema changes, or user-visible side effects.

**Why this priority**: The refactor must reduce maintenance risk without adding
operational or deployment risk.

**Independent Test**: Run the complete existing quality gates and inspect dependency
and schema manifests for changes.

**Acceptance Scenarios**:

1. **Given** the full existing test suite, **When** it runs after the refactor,
   **Then** it passes.
2. **Given** the runtime dependency manifest, **Then** no new runtime dependency is
   required.
3. **Given** the persisted data schema, **Then** no migration is required and existing
   data remains usable.

---

### Edge Cases

- The repository contains no modules explicitly named "user controller" or "session
  controller". The scope is therefore interpreted as extracting business logic from the
  existing endpoint handlers, including media, watch, stats, flags, batch,
  configuration, and move behavior.
- Logic shared by multiple endpoints must remain consistent after extraction.
- Extraction must not introduce circular dependencies between the service layer and the
  HTTP boundary.
- Endpoint-specific validation and error mapping must remain at the boundary so status
  codes and error shapes do not drift.
- Existing transaction, concurrency, and failure-recovery behavior must remain
  unchanged.
- Optional or degraded modes, such as a missing media directory or unavailable media
  probe, must behave as they do today.
- Existing watch-session semantics, including the documented inactivity gap, must not
  change.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: All existing endpoint URLs and HTTP methods MUST remain unchanged.
- **FR-002**: Request payloads, response payloads, response headers, status codes, and
  error shapes MUST remain unchanged.
- **FR-003**: Business logic currently embedded in endpoint handlers MUST move into
  dedicated service modules.
- **FR-004**: Endpoint handlers MUST act as thin adapters that validate input, delegate
  to the service layer, and map results or errors to the HTTP response.
- **FR-005**: The service layer MUST NOT depend on HTTP request or response objects or
  on framework-specific request context.
- **FR-006**: The existing integration tests MUST pass without modification; no
  assertions may be weakened, skipped, or removed.
- **FR-007**: Edge-case behavior for missing resources, invalid input, conflicts, and
  empty results MUST be preserved.
- **FR-008**: Shared business logic MUST be centralized and reused; it MUST NOT be
  duplicated across handlers or service modules.
- **FR-009**: The refactor MUST NOT add runtime dependencies, change the persisted data
  schema, or require a migration.
- **FR-010**: The public API contract exposed through documentation and generated
  schema MUST remain equivalent.
- **FR-011**: Existing watch-session and analytics semantics MUST remain unchanged.
- **FR-012**: Frontend behavior and frontend-facing contracts MUST remain unchanged.

### Key Entities *(include if feature involves data)*

- **Public API Contract**: The externally observable set of endpoint paths, methods,
  request payloads, response payloads, status codes, and error shapes.
- **Route Adapter**: The HTTP boundary that validates input and translates between
  transport concerns and business operations.
- **Service Module**: A cohesive unit of business rules and orchestration that is
  independent of any interface.
- **Integration Test Suite**: The existing behavioral baseline that defines acceptable
  compatibility.
- **Domain Records**: Existing media, watch-session, flag, batch, and configuration
  data whose meaning and persistence must not change.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of existing endpoints remain reachable at the same URL and method.
- **SC-002**: 100% of existing integration tests pass without modification.
- **SC-003**: 0 differences in the public API contract, including paths, request and
  response shapes, status codes, and error formats.
- **SC-004**: 0 endpoint handlers contain direct business logic or persistence calls
  after the refactor, verified by review.
- **SC-005**: 0 new runtime dependencies, database schema changes, or required
  migrations.
- **SC-006**: 100% of extracted service modules have automated tests that run without
  starting an HTTP server.
- **SC-007**: No user-visible behavior changes are reported by the existing tests or by
  manual smoke checks of the primary flows.

## Assumptions

- The repository has no modules named "user controller" or "session controller"; the
  request is interpreted as extracting business logic from the existing API handlers
  into a service layer. If a different codebase was intended, scope must be
  reconfirmed before planning.
- "Legacy controllers" refers to the current HTTP handler modules.
- The existing integration tests are the behavioral contract and must not be edited to
  accommodate the refactor.
- No public API changes, schema changes, or new user-facing features are in scope.
- Existing watch-session semantics and analytics calculations remain authoritative.
- The frontend requires no changes because the public contract is preserved.
