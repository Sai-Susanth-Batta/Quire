# GEMINI.md — Quire (Personal Workspace & Academics App)

## 1. Project Overview
Build **Quire**, a single-user, offline-first personal productivity and academics app targeting **Windows Desktop (`.exe`)** and **Android (`.apk`)** from a single **Flutter** codebase, using **Google Drive** as the sole cloud backend.

- **No multi-user features:** No teams, permissions, sharing, or remote database servers.
- **Offline-first:** All tasks, pages, links, and metadata are stored locally first for instant load times and synced to Google Drive.
- **Target UX:** Fast, calm, tactile UI inspired by Google Labs experiments (Edge Eloquent, Pomelli, Stitch).

---

## 2. Tech Stack & Architecture
- **Framework:** Flutter (stable channel, Material 3 base with custom theme tokens).
- **State Management:** `provider` (`ChangeNotifier` + `MultiProvider`) for clean, predictable state across all phases.
- **Typography Package:** `google_fonts` to load `Plus Jakarta Sans`, `Cormorant Garamond` (Italic), and `JetBrains Mono` automatically without manual font bundling.
- **Local Storage:** Local JSON/Markdown files in the app documents directory (`path_provider`) + lightweight local cache for opened PDFs (downloaded on-demand when opened; no cache-clearing UI needed).
- **Cloud Sync:** Google Sign-In (`google_sign_in`) + Google Drive API (`googleapis` / `drive/v3`) storing files inside a dedicated `PersonalWorkspace/` folder in the user's Google Drive.
- **Built-in PDF Viewer:** Native Flutter PDF viewer package (e.g., `pdfrx` or `syncfusion_flutter_pdfviewer`) capable of opening a file directly at a saved page index and reporting page changes.
- **Notifications:** `flutter_local_notifications` + `workmanager` (Android) for local scheduled alerts.

---

## 3. Core Features & Business Logic

### A. Today (Home Screen — Opens First)
- **4:00 AM Logical Day Reset:**
  - Define the active logical date as `DateTime.now().subtract(Duration(hours: 4))` formatted as `YYYY-MM-DD`.
  - Never delete past tasks. At 4:00 AM, the Today view simply loads the new date's task file (starting blank unless tasks were scheduled for today or triggered by a recurrence rule).
- **Past Unfinished Tasks Banner:**
  - Query all uncompleted tasks with `date < activeLogicalDate` that have not been dropped.
  - Display a compact banner at the top of Today listing them with 3 inline actions per task:
    1. **Move to Today** (updates task date to `activeLogicalDate`).
    2. **Pick Date** (opens date picker to reschedule).
    3. **Drop** (marks as `dropped: true` so it stays archived on its original date without reappearing).
- **Task Description Pop-up:**
  - Tapping any task opens a compact floating modal/bottom sheet (not a full screen) to view/edit a plain-text description and deadline/recurrence details.
- **Recurring Tasks:**
  - Support simple weekly/daily recurrence rules (e.g., every Wednesday, every day) that auto-populate into Today on matching logical dates.

### B. Academics (Study Hub)
- **Subject Management:**
  - User can **Add**, **Archive** (hides from active list without deleting Drive files), and **Delete** subjects.
  - **Safe Delete:** Deleting a subject requires a confirmation dialog and moves the subject's folder to **Google Drive Trash** (`trashed: true`), never permanently deleting it.
- **Textbooks & PDFs:**
  - Display PDFs linked/uploaded under each subject's Drive folder as clean cards showing title, progress bar, and monospace page indicator (e.g., `p. 164 / 620`).
  - **Auto-Bookmarking Viewer:** Tapping **Resume** opens the PDF inside the app directly at `last_page_read` and automatically saves the latest page number on close/page change. (No extra "jump to page" box or night filter needed.)
  - **Quick Reading Task (`+ Read`):** Every book card has a `+ Read` button beside it that opens a tiny inline prompt (e.g., `"Read K.N. King — pp. 165–180"`) and immediately adds it as a task on the **Today** list.
- **Syllabus & Resource Links (Compulsory):**
  - Inside each subject, include a clean section to add, edit, delete, and open clickable external URLs (YouTube playlists, websites, course portals).

### C. Calendar
- Month and week grid displaying indicator dots on dates that have scheduled tasks or deadlines.
- Tapping any past or future date displays that day's tasks and lets the user schedule new tasks or deadlines.
- Tasks scheduled for future dates automatically appear on **Today** when that logical date arrives.

### D. Pages (Notion-Style Notes)
- Lightweight text pages for general notes (no heavy block editor required).
- Supports clean text editing and **clickable links** (auto-detected URLs or `[label](url)` format).

### E. Search & Notifications
- **Basic Search:** Single global search bar that searches across Page titles/content, Subject PDFs, and Syllabus/Resource links.
- **Local Notifications:**
  1. **Approaching Deadlines:** Schedule local notifications for calendar deadlines (default: 1 day before at 9:00 AM and morning of the deadline at 9:00 AM, configurable per task).
  2. **Morning Unfinished-Task Reminder:** Daily morning notification (default: 9:00 AM) *only if* there are uncompleted tasks from previous logical days waiting to be scheduled.

---

## 4. Google Drive Folder Structure & Sync Rules

### Folder Structure (File-per-item to prevent conflicts)
PersonalWorkspace/
├── meta/
│   ├── subjects.json          # Subject list, archived flags, resource links, PDF bookmarks
│   └── recurring.json         # Recurring task definitions
├── tasks/
│   └── YYYY-MM-DD.json        # One small file per logical date
├── pages/
│   └── <page-uuid>.md         # One Markdown/text file per note page
└── academics/
    └── <subject-id>/
        └── *.pdf              # Textbook and lecture PDFs

### Sync Schedule & Conflict Policy
- **Triggers:**
  1. **On App Open** & **On Local Change** (debounced a few seconds after edits).
  2. **Manual "Sync Now" Button** (always accessible in the sidebar/top bar with last-synced timestamp).
  3. **Foreground Timer:** Every **10 minutes** while the app is open.
  4. **Android Background Sync:** Every **15 minutes** via `WorkManager` when closed (to refresh upcoming local deadline notifications).
- **Conflict Resolution:** Simple **Last-Saved-Wins** using `updatedAt` UTC timestamps.

---

## 5. UI Design System (Obsidian Sage & Mist Forest)

### Color Tokens (With Light / Dark Toggle)
- **Dark Mode — Obsidian Sage (Default):**
  - Background Canvas: `#0D110F`
  - Surface / Cards: `#151B18`
  - Elevated / Modals: `#1D2521`
  - Border: `rgba(255, 255, 255, 0.08)`
  - Primary Text: `#ECF2EE` | Muted Text: `#8FA197`
  - Accent: `#86EFAC` (soft sage) with dark text `#0B1A11` on accent buttons.
- **Light Mode — Mist Forest:**
  - Background Canvas: `#F4F7F5`
  - Surface / Cards: `#FFFFFF`
  - Elevated / Modals: `#EAF0EC`
  - Border: `rgba(15, 30, 22, 0.09)`
  - Primary Text: `#14221B` | Muted Text: `#5A6E63`
  - Accent: `#1F6E43` (forest green) with white text on accent buttons.

### Typography & Geometry
- **UI Font:** `Plus Jakarta Sans` (via `google_fonts`).
- **Editorial / Cursive Accent Font:** `Cormorant Garamond` Italic (via `google_fonts`) for the **Quire** brand wordmark, subtle accent phrases beside tab headers, and the **Pages** title.
- **Monospace Font:** `JetBrains Mono` (via `google_fonts`) strictly for dates, page numbers (`p. 164 / 620`), and sync timestamps.
- **Shapes:** Generous squircle cards (`16px–20px` radius) and full pill buttons/tabs (`999px` radius).
- **Responsive Layout:**
  - **Windows Desktop (`width >= 800px`):** Slim left navigation sidebar (Today, Academics, Calendar, Pages, Search, Theme Toggle, Sync Now) + centered spacious content column.
  - **Android Mobile (`width < 800px`):** Floating pill bottom navigation bar with 4 icons (Today, Academics, Calendar, Pages) and top bar icons for Search, Theme Toggle, and Sync Now.

---

## 6. Phased Build Plan (Execute One Phase at a Time)
Do NOT generate the entire app in one shot. Complete and verify each phase before moving to the next:
1. **Phase 1 — UI Shell & Today Tab (Local):** Implement the Obsidian Sage / Mist Forest theme, typography (`Plus Jakarta Sans`, `Cormorant Garamond` Italic, `JetBrains Mono`), responsive sidebar/bottom pill nav, 4:00 AM logical date engine, Today task list, Past Unfinished banner, and floating task description modal using local JSON storage.
2. **Phase 2 — Calendar, Recurring Tasks & Pages (Local):** Add the Calendar grid with future scheduling, recurring task rules, Pages editor with clickable links, and Global Search.
3. **Phase 3 — Academics & Built-in PDF Viewer (Local):** Add Subject CRUD + Archive, Syllabus/Resource Links, local PDF picking/viewing with auto-saved `last_page_read`, and the `+ Read` task button.
4. **Phase 4 — Google Drive Sync & Notifications:** Wire up Google OAuth, `PersonalWorkspace/` folder sync (instant + 10m foreground + 15m Android background + manual Sync Now), Drive Trash on subject delete, and local notifications for deadlines + 9:00 AM unfinished task reminders.

---

## 7. Agent Guardrails & Code Standards
- **Modular Structure:** Keep code cleanly organized under `lib/theme/`, `lib/models/`, `lib/services/`, `lib/providers/`, `lib/screens/`, and `lib/widgets/`. Do not dump everything into `main.dart`.
- **Verification:** Always run `flutter analyze` after making code changes and fix all errors or warnings before finishing a task.
- **Secrets & Security:** Never hardcode OAuth client secrets, API keys, or personal credentials in source files. Use environment/config files excluded via `.gitignore`.
- **Scope Discipline:** Only install packages and implement features required for the current active phase. Leave placeholder screens for upcoming phases.