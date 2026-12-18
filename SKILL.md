---
name: figma-wiki-sync
description: Sync Figma design Pages to matching Confluence Data Center Wiki child pages with versioned titles and direct requirement links. Use for requests like 同步 V5.21 到 Wiki, checking which Figma Pages are already synced, or publishing a selected requirement.
---

# Figma → Confluence Wiki

Use the Figma connector to enumerate Pages, then use [scripts/Sync-Wiki.ps1](scripts/Sync-Wiki.ps1) for Confluence lookup, publishing, and verification. The script reads the current Windows user's PAT from Windows Credential Manager and uses Confluence's REST API.

## Prepare the manifest

1. Identify the requested Figma file and release version. Use its file key and list top-level Pages with Figma metadata. Record the exact Page titles and IDs. When available, open a Figma connector session before reading the file.
2. Read the local `config.local.json` for the Confluence space and the approved category-to-parent map. If configuration or a PAT is missing, use the setup instructions in [README.md](README.md). The configuration and PAT belong to the local environment.
3. Follow [manifest.example.json](manifest.example.json). For a single-page request, put only that Page in the manifest. For a whole version, include all Pages and explicitly list any user-directed exclusions in `skip`. Divider titles surrounded by hyphens are skipped. If a Page title has no mapped category, set `folder` only when its destination is known from the user's instructions or established context. Leave the rest unresolved and ask about them together while completing authorized, unambiguous items.
4. Save the manifest outside the installed skill and the shareable repository so it remains separate from the reusable files.

## Preview, publish, and verify

- Run `Sync-Wiki.ps1 -ManifestPath <manifest>` first. This is read-only. Inspect the CSV, including existing matches, conflicts, unresolved folders, and pages ready to publish. For a status-only question, report the preview.
- When the user asks to publish or sync, run the same command with `-Publish`. The script checks candidate titles again before creating. It leaves matching pages and conflicts alone and writes only pages with a resolved folder. The default body contains one link named **需求链接**. Screenshots and attachments are outside this publishing flow.
- Use the result CSV and API readback to report the actual outcomes and links. Treat a failed or timed-out create as ambiguous until the page has been looked up by title. The script checks after a failed create and does not automatically resend that request. Rerun a read-only preview before retrying ambiguous entries.
- Keep the PAT for reuse. When it expires, replace it using `-StorePersonalAccessToken` with a manifest that has at least one resolved folder. Credential setup is read-only against Wiki pages.
