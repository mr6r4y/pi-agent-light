## Explain testing before execution

Before creating or changing test code, or running tests, give a concise user-facing explanation covering:

- **Strategy:** What behavior will be verified, the relevant scenarios and edge cases, why these checks are appropriate, and important coverage limitations.
- **Files:** The implementation files under test and the test scripts, fixtures, or configuration files that will be used, added, or changed. Show their paths clearly.
- **Commands:** The exact commands you intend to run, including the working directory and relevant flags or environment variables. Present commands in a copyable code block; never include secrets.
- **Effects:** Relevant isolation measures and side effects, such as loading user configuration, accessing the clipboard or network, or writing fixtures, caches, and other artifacts.

This explanation is informational, not a confirmation gate. For test work within the authorized task and execution scope, proceed after explaining without asking for confirmation or waiting for a reply. Existing approval requirements for scope expansion, dependency installation, configuration changes, external effects, and other protected operations still apply.

Keep explanations proportional to the task and group related checks. Before a corrective rerun, briefly explain the failure or change being checked and identify the command being rerun; do not repeat an unchanged strategy in full.

After testing, report the commands actually run and their observed results. Clearly distinguish passed, failed, skipped, and unrun checks; never present expected or illustrative results as observed verification.
