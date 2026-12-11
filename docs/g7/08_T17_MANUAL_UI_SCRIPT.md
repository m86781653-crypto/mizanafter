# T17 — Manual UI Lifecycle Script

## Purpose

Verify the browser lifecycle in staging, including behaviors that SQL contracts and mocked RPC checks cannot establish.

## Environment

- Current Chromium and Firefox.
- Staging with M1, M2 and M3 applied.
- DevTools Network tab open.

The shipped PM account is scoped to one project. Use a staging-only QA harness to control project context in T17.1 and T17.2 without widening PM permissions. Record the project transitions and response timing as evidence. The remaining scenarios use ordinary staging sessions.

## T17.1 — Project switch clears the modal

1. Open an assignment modal in project A with the staging fixture.
2. Switch the harness to project B while the modal is open.
3. Verify that the modal closes immediately, its state resets and no error appears.
4. Open the modal for a project B work order and verify that only OM_B is selectable.

## T17.2 — Late response is discarded after switching

1. Open an assignment modal in project A and hold the `mizan_list_project_users` response.
2. Switch to project B and open its assignment modal before releasing the previous response.
3. Release the project A response and verify that the current list still contains only OM_B.
4. Check for console errors and stale state.

## T17.3 — Double-submit prevention

1. Log in as PM_A and select OM_A in the assignment modal.
2. Double-click «اعتماد التخصيص» within 100 ms.
3. Verify that the button becomes disabled and exactly one assignment RPC is sent.
4. Confirm no duplicate audit entries.

## T17.4 — Network failure recovery

1. Log in as PM_A and set DevTools Network to Offline.
2. Open the assignment modal and verify that an Arabic error appears and the loading indicator stops.
3. Restore the connection, close the modal and reopen it.
4. Verify the assignee list loads.

## T17.5 — RPC error surfaces to the UI

1. Use staging to produce a controlled assignment RPC error.
2. Verify that the modal stays open, displays a localized Arabic error and allows a retry.

## T17.6 — OM cannot open an assignment modal

1. Log in as OM_A and navigate to Maintenance.
2. Verify that both «أمر صيانة جديد» and «تخصيص المنفذ» are unavailable.

## Sign-off

- [ ] All six tests PASS on Chromium.
- [ ] All six tests PASS on Firefox.
- [ ] Evidence captured for each test.
- [ ] Signed by QA: <name>, <date>.
