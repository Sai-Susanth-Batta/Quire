/* Quire static site interactions — lightweight vanilla JS, zero dependencies. */
(function () {
  "use strict";

  const root = document.documentElement;
  root.classList.add("js-ready");

  /* 1. Theme Toggle — Obsidian Sage (dark default) / Mist Forest (light) */
  const THEME_KEY = "quire-site-theme";
  const themeBtn = document.getElementById("theme-toggle");
  const themeLabel = document.getElementById("theme-label");
  const themeMeta = document.querySelector('meta[name="theme-color"]');

  function readStoredTheme() {
    try {
      const value = window.localStorage.getItem(THEME_KEY);
      return value === "light" || value === "dark" ? value : null;
    } catch (_) {
      return null;
    }
  }

  function storeTheme(theme) {
    try {
      window.localStorage.setItem(THEME_KEY, theme);
    } catch (_) {
      /* Ignore storage errors in restricted contexts */
    }
  }

  function applyTheme(theme) {
    root.setAttribute("data-theme", theme);
    if (themeMeta) {
      themeMeta.setAttribute("content", theme === "dark" ? "#0D110F" : "#F4F7F5");
    }
    if (themeBtn) {
      themeBtn.setAttribute(
        "aria-label",
        theme === "dark" ? "Switch to Mist Forest light theme" : "Switch to Obsidian Sage dark theme"
      );
      themeBtn.setAttribute("aria-pressed", theme === "light" ? "true" : "false");
    }
    if (themeLabel) {
      themeLabel.textContent = theme === "dark" ? "Light" : "Dark";
    }
  }

  applyTheme(readStoredTheme() || "dark");

  if (themeBtn) {
    themeBtn.addEventListener("click", function () {
      const next = root.getAttribute("data-theme") === "dark" ? "light" : "dark";
      applyTheme(next);
      storeTheme(next);
    });
  }

  /* Helper utilities */
  function el(tag, className, text) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (typeof text === "string") node.textContent = text;
    return node;
  }

  function createCheckSvg() {
    const ns = "http://www.w3.org/2000/svg";
    const svg = document.createElementNS(ns, "svg");
    svg.setAttribute("width", "11");
    svg.setAttribute("height", "11");
    svg.setAttribute("viewBox", "0 0 24 24");
    svg.setAttribute("fill", "none");
    svg.setAttribute("stroke", "currentColor");
    svg.setAttribute("stroke-width", "3.2");
    svg.setAttribute("stroke-linecap", "round");
    svg.setAttribute("stroke-linejoin", "round");
    const path = document.createElementNS(ns, "path");
    path.setAttribute("d", "m20 6-11 11-5-5");
    svg.appendChild(path);
    return svg;
  }

  function buildTaskButton(task, onToggle) {
    const btn = el("button", "mini-task");
    btn.type = "button";
    btn.setAttribute("role", "checkbox");
    btn.setAttribute("aria-checked", String(task.done));

    const check = el("span", "mini-check");
    check.setAttribute("aria-hidden", "true");
    check.appendChild(createCheckSvg());

    const label = el("span", "mini-task-text", task.title);
    const badge = el("span", "tag " + (task.badgeClass || ""), task.badge || "today");

    btn.appendChild(check);
    btn.appendChild(label);
    btn.appendChild(badge);
    btn.addEventListener("click", onToggle);
    return btn;
  }

  /* 2. Interactive Preview Rail Tab Switching */
  const railTabs = document.querySelectorAll(".rail-btn[data-tab]");
  const panels = {
    today: document.getElementById("panel-today"),
    timetable: document.getElementById("panel-timetable"),
    academics: document.getElementById("panel-academics"),
    pages: document.getElementById("panel-pages"),
    sync: document.getElementById("panel-sync"),
  };

  function selectTab(tabName) {
    railTabs.forEach(function (tab) {
      tab.setAttribute("aria-selected", String(tab.getAttribute("data-tab") === tabName));
    });
    Object.keys(panels).forEach(function (key) {
      if (panels[key]) {
        panels[key].hidden = key !== tabName;
      }
    });
  }

  railTabs.forEach(function (tab) {
    tab.addEventListener("click", function () {
      selectTab(tab.getAttribute("data-tab"));
    });
  });

  /* 3. Interactive Today Tab Preview (Quick Add + Past Unfinished Banner) */
  const todayListEl = document.getElementById("preview-today-list");
  const taskForm = document.getElementById("preview-task-form");
  const taskInput = document.getElementById("preview-task-input");
  const pastBanner = document.getElementById("preview-past-banner");
  const pastMoveBtn = document.getElementById("past-move-btn");
  const pastDropBtn = document.getElementById("past-drop-btn");

  const todayTasks = [
    { title: "Submit OS assignment before midnight", badge: "due 23:59", badgeClass: "", done: false },
    { title: "Upload Discrete Math syllabus link", badge: "synced", badgeClass: "tag-accent", done: true },
  ];

  function renderTodayTasks() {
    if (!todayListEl) return;
    todayListEl.innerHTML = "";
    todayTasks.forEach(function (task) {
      todayListEl.appendChild(
        buildTaskButton(task, function () {
          task.done = !task.done;
          renderTodayTasks();
        })
      );
    });
  }

  if (pastMoveBtn && pastBanner) {
    pastMoveBtn.addEventListener("click", function () {
      todayTasks.unshift({
        title: "Revise graph traversal notes",
        badge: "moved",
        badgeClass: "tag-warning",
        done: false,
      });
      pastBanner.hidden = true;
      renderTodayTasks();
    });
  }

  if (pastDropBtn && pastBanner) {
    pastDropBtn.addEventListener("click", function () {
      pastBanner.hidden = true;
    });
  }

  if (taskForm && taskInput) {
    taskForm.addEventListener("submit", function (e) {
      e.preventDefault();
      const value = taskInput.value.trim();
      if (!value) return;
      todayTasks.unshift({ title: value, badge: "today", badgeClass: "tag-accent", done: false });
      taskInput.value = "";
      renderTodayTasks();
    });
  }

  renderTodayTasks();

  /* 4. Interactive Hero Timetable Preview (Class | Personal + Holiday toggle) */
  const classBtn = document.getElementById("mode-class");
  const personalBtn = document.getElementById("mode-personal");
  const holidayBtn = document.getElementById("holiday-toggle");
  const previewList = document.getElementById("preview-slots");

  const previewState = {
    mode: "class",
    holiday: false,
  };

  function renderSlot(timeStart, timeEnd, title, subtitle, badgeText, badgeClass, cancelled) {
    const card = el("div", cancelled ? "slot-card cancelled" : "slot-card");

    const time = el("div", "slot-time");
    time.appendChild(document.createTextNode(timeStart));
    time.appendChild(document.createElement("br"));
    time.appendChild(document.createTextNode(timeEnd));

    const body = el("div");
    body.appendChild(el("p", "slot-title", title));
    body.appendChild(el("p", "slot-sub", subtitle));

    const badge = el("span", "tag " + (badgeClass || ""), badgeText);

    card.appendChild(time);
    card.appendChild(body);
    card.appendChild(badge);
    return card;
  }

  function renderTimetablePreview() {
    if (!previewList) return;
    previewList.innerHTML = "";

    if (classBtn) classBtn.setAttribute("aria-pressed", String(previewState.mode === "class"));
    if (personalBtn) personalBtn.setAttribute("aria-pressed", String(previewState.mode === "personal"));
    if (holidayBtn) {
      holidayBtn.setAttribute("aria-pressed", String(previewState.holiday));
      holidayBtn.textContent = previewState.holiday ? "Holiday: On" : "Holiday: Off";
    }

    if (previewState.mode === "class") {
      if (previewState.holiday) {
        const banner = el("div", "holiday-banner");
        banner.appendChild(el("strong", "", "Holiday active for this date"));
        banner.appendChild(
          document.createTextNode(
            "Recurring Monday–Sunday class slots are suppressed today without modifying your weekly schedule."
          )
        );
        previewList.appendChild(banner);
        return;
      }

      previewList.appendChild(
        renderSlot("09:00", "10:00", "Data Structures", "Lecture · Room LH-204", "lecture", "tag-accent", false)
      );
      previewList.appendChild(
        renderSlot("11:00", "12:00", "Linear Algebra", "Override applied for today", "cancelled", "tag-danger", true)
      );
      previewList.appendChild(
        renderSlot("14:00", "16:00", "Systems Lab", "Lab · CS-108 · Group B", "lab", "", false)
      );
      return;
    }

    previewList.appendChild(
      renderSlot(
        "10:30",
        "12:15",
        "Draft Lab Report",
        "Linked task · Synced with Today",
        "Replaces Linear Algebra",
        "tag-warning",
        false
      )
    );
    previewList.appendChild(
      renderSlot(
        "16:30",
        "17:30",
        "Read CLRS — pp. 165–182",
        "Created via + Read from PDF viewer",
        "task block",
        "tag-accent",
        false
      )
    );
    previewList.appendChild(
      renderSlot(
        "20:00",
        "21:00",
        "Review Weekly Notes",
        "Markdown page · Problem sets",
        "personal",
        "",
        false
      )
    );
  }

  if (classBtn) {
    classBtn.addEventListener("click", function () {
      previewState.mode = "class";
      renderTimetablePreview();
    });
  }
  if (personalBtn) {
    personalBtn.addEventListener("click", function () {
      previewState.mode = "personal";
      renderTimetablePreview();
    });
  }
  if (holidayBtn) {
    holidayBtn.addEventListener("click", function () {
      previewState.holiday = !previewState.holiday;
      renderTimetablePreview();
    });
  }
  renderTimetablePreview();

  /* Static mini-task checkboxes inside Timetable preview */
  document.querySelectorAll("#panel-timetable .mini-task").forEach(function (btn) {
    btn.addEventListener("click", function () {
      const checked = btn.getAttribute("aria-checked") === "true";
      btn.setAttribute("aria-checked", String(!checked));
    });
  });

  /* 5. Interactive Academics Preview (+ Read adds to Today preview!) */
  const academicContent = document.getElementById("preview-academic-content");
  const subjectBtns = document.querySelectorAll(".subject-btn[data-subject]");
  const toastEl = document.getElementById("preview-toast");

  const subjects = {
    cs: {
      bookTitle: "C Programming: A Modern Approach",
      page: 164,
      total: 620,
      readLabel: "Read K.N. King — pp. 165–180",
      links: [
        { title: "MIT 6.1810 Lecture Playlist", kind: "YouTube" },
        { title: "Course Syllabus & Lab Rubrics", kind: "Portal" },
      ],
    },
    math: {
      bookTitle: "Introduction to Linear Algebra",
      page: 212,
      total: 580,
      readLabel: "Read Strang — pp. 213–228",
      links: [
        { title: "3Blue1Brown Essence Series", kind: "YouTube" },
        { title: "Problem Set Archive (PDF)", kind: "Resource" },
      ],
    },
  };

  let activeSubjectKey = "cs";
  let toastTimer = null;

  function showPreviewToast(message) {
    if (!toastEl) return;
    toastEl.textContent = message;
    toastEl.hidden = false;
    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(function () {
      toastEl.hidden = true;
    }, 3200);
  }

  function renderAcademics() {
    if (!academicContent) return;
    const data = subjects[activeSubjectKey];
    academicContent.innerHTML = "";

    subjectBtns.forEach(function (btn) {
      btn.setAttribute("aria-pressed", String(btn.getAttribute("data-subject") === activeSubjectKey));
    });

    const card = el("div", "academic-card");
    const top = el("div", "academic-card-top");
    top.appendChild(el("strong", "", data.bookTitle));
    top.appendChild(el("span", "", "p. " + data.page + " / " + data.total));

    const track = el("div", "progress-track");
    const fill = el("div", "progress-fill");
    fill.style.width = Math.round((data.page / data.total) * 100) + "%";
    track.appendChild(fill);

    const actions = el("div", "academic-actions");
    const resumeBtn = el("button", "mini-pill-btn accent", "Resume");
    resumeBtn.type = "button";
    resumeBtn.addEventListener("click", function () {
      showPreviewToast("In Quire, this opens directly at page " + data.page + " with auto-bookmarking.");
    });

    const readBtn = el("button", "mini-pill-btn", "+ Read");
    readBtn.type = "button";
    readBtn.addEventListener("click", function () {
      todayTasks.unshift({
        title: data.readLabel,
        badge: "reading",
        badgeClass: "tag-accent",
        done: false,
      });
      renderTodayTasks();
      showPreviewToast('Added "' + data.readLabel + '" to the Today preview tab.');
    });

    actions.appendChild(resumeBtn);
    actions.appendChild(readBtn);
    card.appendChild(top);
    card.appendChild(track);
    card.appendChild(actions);
    academicContent.appendChild(card);

    data.links.forEach(function (link) {
      const row = el("div", "resource-row");
      row.appendChild(el("span", "", link.title));
      row.appendChild(el("span", "tag", link.kind));
      academicContent.appendChild(row);
    });
  }

  subjectBtns.forEach(function (btn) {
    btn.addEventListener("click", function () {
      activeSubjectKey = btn.getAttribute("data-subject");
      renderAcademics();
    });
  });

  renderAcademics();

  /* 6. Interactive Pages Preview (Editable Markdown + Live Link Extraction) */
  const pageTabsEl = document.getElementById("preview-page-tabs");
  const pageTitleEl = document.getElementById("preview-page-title");
  const pageBodyEl = document.getElementById("preview-page-body");
  const pageLinksEl = document.getElementById("preview-page-links");
  const newPageBtn = document.getElementById("preview-new-page");

  const samplePages = [
    {
      title: "Exam Prep Notes",
      body: "Review [Lecture 08 slides](https://example.edu/l08) before Friday.\nCompare paging vs segmentation.\nReference: https://pages.cs.wisc.edu/~remzi/OSTEP/",
    },
    {
      title: "Semester Reading",
      body: "Finish chapter 12 pointers notes.\nBookmark [MIT OCW Recitation](https://ocw.mit.edu/) for recursion practice.",
    },
  ];
  let activePageIdx = 0;

  function renderPageLinks(text) {
    if (!pageLinksEl) return;
    pageLinksEl.innerHTML = "";

    const found = [];
    const mdRegex = /\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)/g;
    let match;
    while ((match = mdRegex.exec(text)) !== null) {
      found.push(match[1]);
    }

    const stripped = text.replace(mdRegex, " ");
    const urlRegex = /https?:\/\/[^\s)]+/g;
    while ((match = urlRegex.exec(stripped)) !== null) {
      found.push(match[0].replace(/^https?:\/\//, "").slice(0, 28));
    }

    if (found.length === 0) {
      pageLinksEl.appendChild(el("span", "", "Type [label](https://...) or a URL to detect links."));
      return;
    }

    found.slice(0, 4).forEach(function (label) {
      pageLinksEl.appendChild(el("span", "rendered-link-chip", label));
    });
  }

  function renderPages() {
    if (!pageTabsEl || !pageTitleEl || !pageBodyEl) return;
    pageTabsEl.innerHTML = "";

    samplePages.forEach(function (pg, idx) {
      const chip = el("button", "page-chip", pg.title || "Untitled");
      chip.type = "button";
      chip.setAttribute("aria-pressed", String(idx === activePageIdx));
      chip.addEventListener("click", function () {
        activePageIdx = idx;
        renderPages();
      });
      pageTabsEl.appendChild(chip);
    });

    const current = samplePages[activePageIdx];
    pageTitleEl.value = current.title;
    pageBodyEl.value = current.body;
    renderPageLinks(current.body);
  }

  if (pageTitleEl) {
    pageTitleEl.addEventListener("input", function () {
      samplePages[activePageIdx].title = pageTitleEl.value;
      const chips = pageTabsEl.querySelectorAll(".page-chip");
      if (chips[activePageIdx]) {
        chips[activePageIdx].textContent = pageTitleEl.value || "Untitled";
      }
    });
  }

  if (pageBodyEl) {
    pageBodyEl.addEventListener("input", function () {
      samplePages[activePageIdx].body = pageBodyEl.value;
      renderPageLinks(pageBodyEl.value);
    });
  }

  if (newPageBtn) {
    newPageBtn.addEventListener("click", function () {
      if (samplePages.length >= 4) {
        samplePages.shift();
      }
      samplePages.push({
        title: "Untitled Note " + (samplePages.length + 1),
        body: "Quick thought + [Docs](https://github.com/Sai-Susanth-Batta/Quire)",
      });
      activePageIdx = samplePages.length - 1;
      renderPages();
    });
  }

  renderPages();

  /* 7. Interactive Sync Preview */
  const syncBtn = document.getElementById("preview-sync-btn");
  const syncLabel = document.getElementById("sync-state-label");
  const syncSub = document.getElementById("sync-state-sub");

  if (syncBtn && syncLabel && syncSub) {
    syncBtn.addEventListener("click", function () {
      syncBtn.disabled = true;
      syncLabel.textContent = "Syncing…";
      syncSub.textContent = "Checking Quire/ modified timestamps";
      window.setTimeout(function () {
        const now = new Date();
        const hh = String(now.getHours()).padStart(2, "0");
        const mm = String(now.getMinutes()).padStart(2, "0");
        const ss = String(now.getSeconds()).padStart(2, "0");
        syncLabel.textContent = "Synced";
        syncSub.textContent = "Last synced " + hh + ":" + mm + ":" + ss + " · Quire/";
        syncBtn.disabled = false;
      }, 650);
    });
  }

  /* 8. MCP Tool Category Filter */
  const filterButtons = document.querySelectorAll("[data-filter]");
  const toolPills = document.querySelectorAll("[data-category]");

  filterButtons.forEach(function (button) {
    button.addEventListener("click", function () {
      const target = button.getAttribute("data-filter");
      filterButtons.forEach(function (b) {
        b.setAttribute("aria-pressed", String(b === button));
      });
      toolPills.forEach(function (pill) {
        const match = target === "all" || pill.getAttribute("data-category") === target;
        pill.classList.toggle("is-hidden", !match);
      });
    });
  });

  /* 9. Subtle Scroll Reveal */
  const revealItems = document.querySelectorAll("[data-reveal]");
  const prefersReduced =
    window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  if (prefersReduced || !("IntersectionObserver" in window)) {
    revealItems.forEach(function (item) {
      item.classList.add("is-visible");
    });
    return;
  }

  const observer = new IntersectionObserver(
    function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add("is-visible");
          observer.unobserve(entry.target);
        }
      });
    },
    { threshold: 0.12, rootMargin: "0px 0px -24px 0px" }
  );

  revealItems.forEach(function (item) {
    observer.observe(item);
  });
})();
