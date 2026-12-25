# Quire

A cross-platform personal productivity and academic workspace built with **Flutter** for **Windows** and **Android**, featuring two-way **Google Drive** synchronization, a built-in PDF reader, timetable management, and an accompanying **Cloudflare Worker MCP server** for AI assistant integration.

- **Website:** [https://sai-susanth-batta.github.io/Quire/](https://sai-susanth-batta.github.io/Quire/)
- **Privacy Policy:** [https://sai-susanth-batta.github.io/Quire/privacy.html](https://sai-susanth-batta.github.io/Quire/privacy.html)

---

## Features

### Daily Tasks & Task Calendar
- **4:00 AM Daily Reset:** Opens on a clean daily to-do list that rolls over at 4:00 AM, with options to push unfinished tasks forward.
- **Task Calendar & Recurring Tasks:** Browse tasks by date and schedule recurring tasks.
- **Deadlines, Reminders & History:** Set optional deadlines and reminder times, toggle completion, and safely drop/archive tasks without losing history.

### Timetable & Academic Management
- **Recurring Class Timetable:** Manage weekly class slots (Monday–Sunday) with room numbers, faculty/course notes, and slot types (`lecture`, `lab`, `tutorial`, `seminar`).
- **Holidays & Per-Date Overrides:** Toggle holidays for specific dates or cancel/restore individual class occurrences without modifying the recurring schedule.
- **Personal Time Blocks:** Schedule personal blocks on specific dates with automatic conflict detection against active classes and optional task linking.
- **Subjects & Resource Links:** Add, archive, or delete academic subjects (moves deleted folders to Drive Trash) and organize syllabus/resource links per subject.

### Notes, Search & Built-in PDF Viewer
- **Markdown Note Pages:** Create and edit Markdown pages for notes, text, and links.
- **Built-in PDF Viewer:** Open academic PDFs directly inside the app with automatic resume from the last read page and quick read-task creation.
- **Workspace Search:** Quickly search across tasks, pages, and academic content.

### Two-Way Google Drive Sync
- **Scoped Access:** Uses Google's restricted `https://www.googleapis.com/auth/drive.file` scope so Quire only accesses files and folders it creates.
- **Automatic & Manual Sync:** Syncs every **10 minutes** while active, every **15 minutes** in the background, plus on-demand manual sync.
- **Safe Deletions:** Deleting subjects or files moves them to Google Drive Trash rather than permanently erasing them.

### Local Notifications
- **Deadline & Reminder Alerts:** Timely local notifications for upcoming task deadlines and scheduled reminders.
- **Next-Morning Follow-ups:** Morning reminders for unfinished tasks carried over from the previous day.

### Design & Cross-Platform UX
- **Adaptive Layout:** Bottom navigation bar on Android and a collapsible left sidebar on Windows.
- **Theming & Typography:** Dual themes with Light and Dark mode toggles and *Cormorant Garamond* typographic accents.

### AI Assistant Integration (`quire-mcp-worker`)
- **Cloudflare Worker MCP Server:** Exposes Quire's Google Drive workspace over Model Context Protocol (MCP) for seamless AI assistant access.
- **Supported Operations:**
  - Read, create, update, complete, and archive tasks.
  - Inspect daily timetables, manage recurring class slots, toggle holidays, cancel/restore single classes, and schedule personal blocks.
  - Create and update Markdown note pages.
  - Manage subject resource/syllabus links.
  - List, rename, trash Drive files, and upload PDFs directly from URLs into subject folders.

---

## Google Drive Workspace Structure

Quire stores all synced data cleanly inside a single `Quire/` root folder in Google Drive:

```text
Quire/
├── timetable.json          # Recurring class slots, holidays, overrides, personal blocks
├── tasks/
│   └── YYYY-MM-DD.json     # Daily task lists
├── pages/
│   └── <page-id>.md        # Markdown note pages
├── meta/
│   └── subjects.json       # Subject metadata and syllabus/resource links
└── academics/
    └── <subject-id>/       # Subject PDFs and study files
```

---

## Tech Stack

- **App Framework:** Flutter (Windows & Android)
- **Cloud Storage & Auth:** Google Drive API (`drive.file` scope), Google OAuth 2.0, `FlutterSecureStorage`
- **MCP Backend:** Cloudflare Workers (`quire-mcp-worker`)
- **Static Docs:** GitHub Pages (`/docs`)

---

## Configuration & Building

OAuth credentials are never hardcoded in source files. They are read at compile time via `String.fromEnvironment(...)` from a gitignored local JSON file (`config/oauth.local.json`).

### 1. Create `config/oauth.local.json`
Create `config/oauth.local.json` in the project root (ignored by Git) with your Google Cloud OAuth client values:

```json
{
  "QUIRE_GOOGLE_DESKTOP_CLIENT_ID": "your-desktop-client-id.apps.googleusercontent.com",
  "QUIRE_GOOGLE_DESKTOP_CLIENT_SECRET": "your-desktop-client-secret",
  "QUIRE_GOOGLE_ANDROID_SERVER_CLIENT_ID": "your-web-server-client-id.apps.googleusercontent.com"
}
```

### 2. Build Release Binaries

**Android (APK):**
```powershell
flutter build apk --release --dart-define-from-file=config/oauth.local.json
```

**Windows:**
```powershell
flutter build windows --release --dart-define-from-file=config/oauth.local.json
```

---

## MCP Worker Setup (`quire-mcp-worker`)

The accompanying Cloudflare Worker uses encrypted runtime secrets in Cloudflare:
- `GOOGLE_CLIENT_ID`
- `GOOGLE_CLIENT_SECRET`
- `GOOGLE_REFRESH_TOKEN`
- `MCP_API_KEY`
- `MCP_OWNER_PASSCODE`

To update a secret via Wrangler:
```powershell
npx wrangler secret put GOOGLE_REFRESH_TOKEN
```

---

## License

Personal project by **Sai Susanth Batta**.
