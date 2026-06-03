# NOTICE

This repository is a modified distribution of mcporter
(https://github.com/steipete/mcporter), Copyright (c) 2026 Peter Steinberger,
licensed under the MIT License. The full upstream license is preserved verbatim
in [LICENSE](LICENSE).

## Modifications in this fork

- **Per-server serve endpoints.** Each daemon-managed server is exposed on its own
  path `http://127.0.0.1:4748/mcp/<server>` with unprefixed tool names, alongside
  the existing aggregate `/mcp` endpoint.
- **Daemon singleton hardening.** A dedicated bind guard plus lifecycle checks so a
  daemon start does not orphan a still-live owner, and shutdown only removes
  artifacts the process still owns.

These changes track work proposed upstream against mcporter. No warranty is provided;
see the disclaimer in LICENSE.
