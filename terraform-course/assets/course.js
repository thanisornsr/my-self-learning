// Shared behavior for every page of the course. The same file ships in every course folder.
// It needs assets/units.js (COURSE and UNITS) to be loaded first.
// Progress lives in localStorage under the course prefix (COURSE.id + ":"), so it stays in this browser only.
//
// Page hooks that the HTML calls, and that must keep working:
//   trackLesson(N)                      in lesson.html
//   renderQuiz({ unit: N, questions })  in quiz.html (an answer array with more than one index = multi-select)
//   <ul class="checklist" data-unit="N"> in project.html
//   renderIndex(mountElement)           in index.html

const PREFIX = (typeof COURSE !== "undefined" ? COURSE.id : "course") + ":"
const ROOT = new URL("..", document.currentScript.src)

const store = {
  get(key) {
    try { return JSON.parse(localStorage.getItem(PREFIX + key)) } catch { return null }
  },
  set(key, value) {
    try { localStorage.setItem(PREFIX + key, JSON.stringify(value)) } catch {}
  },
}

const Progress = {
  key: (unit, part) => `${PREFIX}unit-${unit}:${part}`,
  get(unit, part) { return store.get(`unit-${unit}:${part}`) },
  set(unit, part, value) { store.set(`unit-${unit}:${part}`, value) },
  reset() {
    Object.keys(localStorage)
      .filter((k) => k.startsWith(PREFIX) && k !== PREFIX + "theme")
      .forEach((k) => localStorage.removeItem(k))
  },
}

// ---------- Small helpers ----------
const ICONS = {
  check: '<path d="M20 6 9 17l-5-5"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  moon: '<path d="M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"/>',
  copy: '<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/>',
  ext: '<path d="M15 3h6v6M10 14 21 3M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/>',
  arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>',
  grid: '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
}
const icon = (name) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${ICONS[name]}</svg>`
const href = (path) => new URL(path, ROOT).href
const units = () => (typeof UNITS !== "undefined" ? UNITS.filter((u) => u.n) : [])
const unitInfo = (n) => units().find((u) => u.n === n)

// Which page is this? { unit, part } for unit pages, { page } for the others.
const HERE = (() => {
  const m = location.pathname.match(/\/unit-(\d+)-[^/]+\/(lesson|quiz|project)\.html$/)
  if (m) return { unit: Number(m[1]), part: m[2] }
  const p = location.pathname.split("/").pop() || "index.html"
  return { page: p }
})()

// ---------- Theme ----------
function currentTheme() {
  const set = document.documentElement.dataset.theme
  if (set) return set
  return matchMedia("(prefers-color-scheme: light)").matches ? "light" : "dark"
}
;(function applySavedTheme() {
  try {
    const t = localStorage.getItem(PREFIX + "theme")
    if (t === "light" || t === "dark") document.documentElement.dataset.theme = t
  } catch {}
})()

// ---------- Unit status ----------
function unitStatus(unit) {
  const lesson = Progress.get(unit, "lesson")
  const quiz = Progress.get(unit, "quiz")
  const project = Progress.get(unit, "project")
  const projectDone = project
    ? Object.keys(project).filter((k) => k !== "total" && project[k]).length
    : 0
  return {
    lesson: Boolean(lesson && lesson.read),
    quiz: quiz ? `${quiz.score}/${quiz.total}` : null,
    quizPassed: Boolean(quiz && quiz.score / quiz.total >= 0.8),
    project: project && project.total ? `${projectDone}/${project.total}` : null,
    projectDone: Boolean(project && project.total && projectDone === project.total),
  }
}
const unitDone = (s) => s.lesson && s.quizPassed && s.projectDone

function partsHTML(u, current) {
  const s = unitStatus(u.n)
  const parts = [
    ["lesson", "Lesson", s.lesson, ""],
    ["quiz", "Quiz", s.quizPassed, s.quiz || ""],
    ["project", "Project", s.projectDone, s.project && !s.projectDone ? s.project : ""],
  ]
  return `<ol class="parts">${parts
    .map(([part, label, done, meta], i) => {
      const cur = current === part ? ' aria-current="page"' : ""
      const state = done ? "done" : ""
      const sr = done ? " (done)" : ""
      return `<li><a class="${state}" href="${href(`${u.dir}/${part}.html`)}"${cur}>
        <span class="dot" aria-hidden="true">${done ? icon("check") : i + 1}</span>${label}<span class="sr">${sr}</span>${
        meta ? ` <span class="meta">${meta}</span>` : ""
      }</a></li>`
    })
    .join("")}</ol>`
}

// ---------- Header ----------
function buildHeader() {
  const header = document.querySelector("header.top")
  if (!header || typeof COURSE === "undefined") return

  // Links to outside docs move out of the header into a "Sources" row under the subtitle.
  const external = [...header.querySelectorAll('a[target="_blank"]')]

  const pageLinks = COURSE.pages
    .map(([file, label]) => {
      const cur = HERE.page === file ? ' aria-current="page"' : ""
      return `<a href="${href(file)}"${cur}>${label}</a>`
    })
    .join("")

  let unitbar = ""
  if (HERE.unit) {
    document.body.classList.add("is-unit")
    const u = unitInfo(HERE.unit)
    if (u) {
      unitbar = `<nav class="unitbar" aria-label="Unit ${u.n} parts">
        <span class="where">Unit ${u.n} · <b>${u.title}</b></span>${partsHTML(u, HERE.part)}</nav>`
    }
  }

  const homeCur = HERE.page === "index.html" ? ' aria-current="page"' : ""
  header.innerHTML = `
    <a class="brand" href="${href("index.html")}"${homeCur} title="All units"><span class="home-mark">${icon("grid")}</span>${COURSE.name}</a>
    ${unitbar}
    <span class="spacer"></span>
    <nav class="pages" aria-label="Course pages">${pageLinks}</nav>
    <button class="icon-btn" id="theme-btn" type="button"></button>
    <span class="readbar" aria-hidden="true"></span>`

  const btn = header.querySelector("#theme-btn")
  const paintBtn = () => {
    const light = currentTheme() === "light"
    btn.innerHTML = icon(light ? "moon" : "sun")
    btn.setAttribute("aria-label", light ? "Switch to dark theme" : "Switch to light theme")
    btn.title = btn.getAttribute("aria-label")
  }
  btn.addEventListener("click", () => {
    const next = currentTheme() === "light" ? "dark" : "light"
    document.documentElement.dataset.theme = next
    try { localStorage.setItem(PREFIX + "theme", next) } catch {}
    paintBtn()
  })
  paintBtn()

  // Skip link
  const main = document.querySelector("main")
  if (main) {
    main.id = main.id || "content"
    const skip = document.createElement("a")
    skip.className = "skip"
    skip.href = "#" + main.id
    skip.textContent = "Skip to content"
    document.body.prepend(skip)
  }

  if (external.length && main) {
    const row = document.createElement("p")
    row.className = "sources"
    row.innerHTML = `<span>Sources:</span>`
    external.forEach((a) => {
      a.innerHTML = a.textContent.replace(/\s*↗\s*$/, "") + icon("ext")
      a.rel = "noopener"
      row.appendChild(a)
    })
    const anchor = main.querySelector(".subtitle") || main.querySelector("h1")
    anchor ? anchor.after(row) : main.prepend(row)
  }
}

// Updates the unit bar after progress changes on this page.
function refreshUnitbar() {
  if (!HERE.unit) return
  const u = unitInfo(HERE.unit)
  const bar = document.querySelector(".unitbar .parts")
  if (u && bar) bar.outerHTML = partsHTML(u, HERE.part)
}

// ---------- Reading aids ----------
function readingBar() {
  const bar = document.querySelector(".readbar")
  if (!bar) return
  const update = () => {
    const max = document.documentElement.scrollHeight - innerHeight
    bar.style.transform = `scaleX(${max > 0 ? Math.min(1, scrollY / max) : 0})`
  }
  addEventListener("scroll", update, { passive: true })
  addEventListener("resize", update)
  update()
}

function slugify(text) {
  return text.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 60)
}

function buildToc() {
  const main = document.querySelector("main")
  if (!main) return
  const heads = [...main.querySelectorAll(":scope > h2, :scope > section > h2")]
  if (heads.length < 4) return
  const used = new Set()
  heads.forEach((h) => {
    if (!h.id) {
      let id = slugify(h.textContent) || "section"
      while (used.has(id) || document.getElementById(id)) id += "-x"
      h.id = id
    }
    used.add(h.id)
  })
  const list = `<ol>${heads.map((h) => `<li><a href="#${h.id}">${h.textContent}</a></li>`).join("")}</ol>`

  const rail = document.createElement("nav")
  rail.className = "toc toc-rail"
  rail.setAttribute("aria-label", "On this page")
  rail.innerHTML = `<p class="toc-title">On this page</p>${list}`
  document.body.appendChild(rail)

  const inline = document.createElement("details")
  inline.className = "toc toc-inline"
  inline.innerHTML = `<summary>On this page · ${heads.length} sections</summary>${list}`
  const after = main.querySelector(":scope > .objectives") || main.querySelector(":scope > .sources") || main.querySelector(":scope > .subtitle")
  after ? after.after(inline) : main.prepend(inline)

  const links = [...rail.querySelectorAll("a")]
  const mark = () => {
    let active = 0
    heads.forEach((h, i) => { if (h.getBoundingClientRect().top < 140) active = i })
    links.forEach((a, i) => a.classList.toggle("active", i === active))
  }
  addEventListener("scroll", mark, { passive: true })
  mark()
}

function addCopyButtons() {
  document.querySelectorAll("main pre").forEach((pre) => {
    if (pre.parentElement.classList.contains("codeblock")) return
    const wrap = document.createElement("div")
    wrap.className = "codeblock"
    pre.before(wrap)
    wrap.appendChild(pre)
    const btn = document.createElement("button")
    btn.type = "button"
    btn.className = "copy"
    btn.innerHTML = `${icon("copy")}<span>Copy</span>`
    btn.setAttribute("aria-label", "Copy code")
    btn.addEventListener("click", async () => {
      const text = pre.innerText.replace(/\n$/, "")
      try {
        await navigator.clipboard.writeText(text)
      } catch {
        const ta = document.createElement("textarea")
        ta.value = text
        document.body.appendChild(ta)
        ta.select()
        document.execCommand("copy")
        ta.remove()
      }
      btn.classList.add("copied")
      btn.querySelector("span").textContent = "Copied"
      setTimeout(() => {
        btn.classList.remove("copied")
        btn.querySelector("span").textContent = "Copy"
      }, 1500)
    })
    wrap.appendChild(btn)
  })
}

function rememberPage() {
  if (!HERE.unit) return
  const u = unitInfo(HERE.unit)
  if (!u) return
  const label = { lesson: "Lesson", quiz: "Quiz", project: "Project" }[HERE.part]
  store.set("last", { path: `${u.dir}/${HERE.part}.html`, label: `Unit ${u.n} · ${label}: ${u.title}` })
}

// ---------- Lesson ----------
// Marks the lesson as read once the reader scrolls near the bottom, or presses the button.
function trackLesson(unit) {
  const main = document.querySelector("main")
  const next = main && main.querySelector(":scope > .next")
  let card = null
  if (next) {
    card = document.createElement("div")
    card.className = "endcard"
    next.before(card)
  }
  const paint = () => {
    if (!card) return
    const read = Boolean((Progress.get(unit, "lesson") || {}).read)
    card.classList.toggle("is-done", read)
    card.innerHTML = read
      ? `<p>${icon("check")} Lesson read. Next, check what stuck with the quiz.</p>
         <a class="btn" href="quiz.html">Take the quiz ${icon("arrow")}</a>`
      : `<p>Finished reading? Mark it so the course page tracks it.</p>
         <button class="btn ghost" type="button">Mark lesson as read</button>`
    const b = card.querySelector("button")
    if (b) b.addEventListener("click", markRead)
  }
  const markRead = () => {
    Progress.set(unit, "lesson", { read: true })
    removeEventListener("scroll", onScroll)
    paint()
    refreshUnitbar()
  }
  const onScroll = () => {
    const nearBottom = innerHeight + scrollY >= document.body.scrollHeight - 200
    if (nearBottom && !(Progress.get(unit, "lesson") || {}).read) markRead()
  }
  paint()
  addEventListener("scroll", onScroll, { passive: true })
}

// ---------- Quiz ----------
// quiz = { unit, questions: [{ q, hint?, options: [...], answer: [indexes], explain }] }
// A question with more than one answer index renders as multi-select.
function renderQuiz(quiz, mount) {
  let state = quiz.questions.map(() => null)
  const total = quiz.questions.length

  const status = document.createElement("div")
  status.className = "quiz-status"
  status.setAttribute("aria-live", "polite")
  mount.before(status)
  const paintStatus = () => {
    const done = state.filter((s) => s !== null).length
    const right = state.filter(Boolean).length
    const best = Progress.get(quiz.unit, "quiz")
    status.innerHTML = `<span><b>${done}</b> of ${total} checked${done ? ` · ${right} right` : ""}</span>
      <span class="bar" aria-hidden="true"><i style="width:${(done / total) * 100}%"></i></span>
      ${best ? `<span>Best: ${best.score}/${best.total}</span>` : ""}`
  }

  const box = (item, qi) => {
    const multi = item.answer.length > 1
    const el = document.createElement("fieldset")
    el.className = "question"
    el.innerHTML = `
      <legend class="sr">Question ${qi + 1}</legend>
      <div class="q"><span class="qn">${qi + 1}.</span>${item.q}</div>
      ${multi ? `<p class="hint">Select all that apply.</p>` : item.hint ? `<p class="hint">${item.hint}</p>` : ""}
      ${item.options
        .map((opt, oi) => `<label><input type="${multi ? "checkbox" : "radio"}" name="q${qi}" value="${oi}"><span>${opt}</span></label>`)
        .join("")}
      <button class="btn ghost small check" type="button" disabled>Check answer</button>
      <div class="explain" aria-live="polite"><span class="verdict"></span> ${item.explain}</div>`

    const checkBtn = el.querySelector(".check")
    el.addEventListener("change", () => {
      checkBtn.disabled = !el.querySelector("input:checked")
    })
    checkBtn.addEventListener("click", () => {
      const picked = [...el.querySelectorAll("input:checked")].map((i) => Number(i.value))
      if (picked.length === 0) return
      const correct = picked.length === item.answer.length && picked.every((p) => item.answer.includes(p))
      state[qi] = correct
      el.querySelectorAll("label").forEach((label, oi) => {
        label.classList.toggle("correct", item.answer.includes(oi))
        label.classList.toggle("wrong", picked.includes(oi) && !item.answer.includes(oi))
      })
      el.querySelectorAll("input, .check").forEach((x) => (x.disabled = true))
      checkBtn.hidden = true
      el.classList.add("answered", correct ? "right" : "miss")
      const verdict = el.querySelector(".verdict")
      verdict.textContent = correct ? "Correct." : "Not quite."
      verdict.className = `verdict ${correct ? "ok" : "bad"}`
      paintStatus()
      finish()
    })
    return el
  }

  const list = document.createElement("div")
  mount.appendChild(list)
  const score = document.createElement("div")
  score.className = "score"
  score.setAttribute("tabindex", "-1")
  mount.appendChild(score)

  const draw = () => {
    state = quiz.questions.map(() => null)
    list.innerHTML = ""
    quiz.questions.forEach((item, qi) => list.appendChild(box(item, qi)))
    score.style.display = "none"
    paintStatus()
  }

  function finish() {
    if (state.some((s) => s === null)) return
    const right = state.filter(Boolean).length
    const best = Progress.get(quiz.unit, "quiz")
    if (!best || right > best.score) Progress.set(quiz.unit, "quiz", { score: right, total })
    const pass = right / total >= 0.8
    score.className = "score" + (pass ? " pass" : "")
    score.style.display = "block"
    score.innerHTML = `<p>Score: <strong>${right} / ${total}</strong>. ${
      pass
        ? "Passed. Move on to the hands-on project."
        : "Aim for 80% or more. Re-read the sections behind the questions you missed, then retake the quiz."
    }</p>
      <div class="actions">
        ${pass ? `<a class="btn" href="project.html">Start the project ${icon("arrow")}</a>` : `<a class="btn" href="lesson.html">Back to the lesson</a>`}
        <button class="btn ghost retake" type="button">Retake quiz</button>
      </div>`
    score.querySelector(".retake").addEventListener("click", () => {
      draw()
      list.scrollIntoView({ block: "start" })
    })
    paintStatus()
    refreshUnitbar()
    score.scrollIntoView({ block: "center" })
    score.focus({ preventScroll: true })
  }

  draw()
}

// ---------- Project checklist ----------
// Any <ul class="checklist" data-unit="N"> gets persistent checkboxes and a progress line.
function bindChecklists() {
  document.querySelectorAll("ul.checklist").forEach((list) => {
    if (list.dataset.bound) return
    list.dataset.bound = "1"
    const unit = list.dataset.unit
    const saved = Progress.get(unit, "project") || {}
    const items = [...list.querySelectorAll(":scope > li")]

    const status = document.createElement("p")
    status.className = "checklist-status"
    status.setAttribute("aria-live", "polite")
    list.before(status)
    const paint = () => {
      const done = items.filter((_, i) => saved[i]).length
      status.classList.toggle("complete", done === items.length)
      status.innerHTML = `<span>${done === items.length ? `${icon("check")} All ${done} done` : `${done} of ${items.length} done`}</span>
        <span class="bar" aria-hidden="true"><i style="width:${(done / items.length) * 100}%"></i></span>`
    }

    items.forEach((li, i) => {
      const text = li.innerHTML
      li.innerHTML = `<label><input type="checkbox"><span>${text}</span></label>`
      const box = li.querySelector("input")
      box.checked = Boolean(saved[i])
      li.classList.toggle("checked", box.checked)
      box.addEventListener("change", () => {
        saved[i] = box.checked
        saved.total = items.length
        Progress.set(unit, "project", saved)
        li.classList.toggle("checked", box.checked)
        paint()
        refreshUnitbar()
      })
    })
    saved.total = items.length
    Progress.set(unit, "project", saved)
    paint()
  })
  refreshUnitbar()
}

// ---------- Index ----------
function renderIndex(mount) {
  const all = units().filter((u) => u.ready)
  const statuses = new Map(all.map((u) => [u.n, unitStatus(u.n)]))
  const partsDone = all.reduce((sum, u) => {
    const s = statuses.get(u.n)
    return sum + s.lesson + s.quizPassed + s.projectDone
  }, 0)
  const unitsDone = all.filter((u) => unitDone(statuses.get(u.n))).length
  const nextUnit = all.find((u) => !unitDone(statuses.get(u.n)))
  const last = store.get("last")

  let target, label
  if (last && last.path) {
    target = last.path
    label = `Continue: ${last.label}`
  } else if (nextUnit) {
    target = `${nextUnit.dir}/lesson.html`
    label = `Start Unit ${nextUnit.n}: ${nextUnit.title}`
  }

  const hero = document.createElement("section")
  hero.className = "hero-progress"
  hero.setAttribute("aria-label", "Your progress")
  hero.innerHTML = `
    <p class="label"><strong>${unitsDone} of ${all.length} units done</strong>
      <span>· ${partsDone} of ${all.length * 3} lessons, quizzes and projects</span></p>
    ${target ? `<a class="btn" href="${href(target)}">${label} ${icon("arrow")}</a>` : `<span class="badge done">Course complete</span>`}
    <div class="bar" role="progressbar" aria-label="Course progress" aria-valuemin="0" aria-valuemax="${all.length * 3}" aria-valuenow="${partsDone}"><i style="width:${(partsDone / (all.length * 3)) * 100}%"></i></div>`
  const top = document.querySelector("main > .sources") || document.querySelector("main > .subtitle")
  top ? top.after(hero) : mount.before(hero)

  let section, body, tierUnits
  const closeTier = () => {
    if (!section) return
    const done = tierUnits.filter((u) => u.ready && unitDone(statuses.get(u.n))).length
    section.querySelector(".count").textContent = `${done} / ${tierUnits.length} done`
  }
  for (const u of UNITS) {
    if (u.tier) {
      closeTier()
      section = document.createElement("section")
      section.className = "tier"
      section.innerHTML = `<div class="tier-head"><h2>${u.tier}</h2><span class="count"></span></div>`
      body = section
      tierUnits = []
      mount.appendChild(section)
      continue
    }
    tierUnits.push(u)
    const card = document.createElement("article")
    if (!u.ready) {
      card.className = "unit-card locked"
      card.innerHTML = `<div class="num">${String(u.n).padStart(2, "0")}</div>
        <div><h3>${u.title}</h3><p>${u.desc}</p></div><span class="badge">coming soon</span>`
    } else {
      const s = statuses.get(u.n)
      const done = unitDone(s)
      const isNext = nextUnit && nextUnit.n === u.n
      card.className = "unit-card" + (done ? " done" : "") + (isNext ? " is-next" : "")
      card.innerHTML = `<div class="num" aria-hidden="true">${done ? icon("check") : String(u.n).padStart(2, "0")}</div>
        <div><h3><a href="${href(u.dir + "/lesson.html")}"><span class="sr">Unit ${u.n}: </span>${u.title}</a>${
          isNext ? `<span class="flag">Up next</span>` : done ? `<span class="sr"> (done)</span>` : ""
        }</h3><p>${u.desc}</p></div>
        ${partsHTML(u)}`
    }
    body.appendChild(card)
  }
  closeTier()

  const reset = document.getElementById("reset")
  if (reset) {
    const row = reset.closest("p") || reset
    row.className = "reset-row"
    row.removeAttribute("style")
    row.insertAdjacentHTML("beforeend", `<span>Progress is saved in this browser only.</span>`)
    reset.classList.add("small")
    reset.addEventListener("click", () => {
      if (confirm("Reset all quiz scores, checklists and read marks for this course?")) {
        Progress.reset()
        location.reload()
      }
    })
  }
}

// ---------- Boot ----------
buildHeader()
rememberPage()
readingBar()
document.addEventListener("DOMContentLoaded", () => {
  bindChecklists()
  addCopyButtons()
  buildToc()
})
