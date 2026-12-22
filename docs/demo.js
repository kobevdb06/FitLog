// The workout to try on the manual page: a small copy of the app's own
// workout screen, with invented numbers. Nothing is kept and nothing is sent.
(function () {
  "use strict";
  const box = document.getElementById("demo");
  const list = document.getElementById("d-list");
  const rest = document.getElementById("d-rest");
  const sheet = document.getElementById("d-sheet");
  const message = document.getElementById("d-message");
  const said = document.getElementById("d-said");

  const REST = 90;
  const TYPES = {
    warmup: ["Warming-up", "W", "Telt niet mee voor volume of records"],
    normal: ["Normaal", null, "Gewone werkset"],
    drop: ["Dropset", "D", "Direct verder met minder gewicht"],
    failure: ["Tot falen", "F", "Tot er geen herhaling meer bij kan"],
  };

  let nextId, exercises, open, restEnd, restLength, task, undo;

  function exercise(name, kg, previous, done) {
    return {
      name,
      sets: previous.map((reps, i) => ({
        id: nextId++, previous: [kg, reps], type: "normal",
        kg: i < done ? kg : "", reps: i < done ? reps : "",
        state: i < done ? "done" : "open",
      })),
    };
  }

  function reset() {
    nextId = 1;
    exercises = [
      exercise("Bench Press", 80, [8, 8, 8, 7], 4),
      exercise("Shoulder Press", 22, [9, 8, 7, 6], 2),
      exercise("Side Lateral Raise", 10, [12, 12, 11, 10], 0),
      exercise("Triceps Pushdown", 25, [12, 12, 10, 10], 0),
    ];
    open = exercises[1];
    restEnd = 0;
    task = 0;
    undo = null;
    sheet.hidden = true;
    message.hidden = true;
    draw();
    drawTask();
  }

  // What to try, in order. `where` finds the thing to point at.
  const TASKS = [
    { title: "Vink een set af", how: "Tik op het lege vakje bij set 3. Wat je vorige keer deed, wordt ingevuld, en je rust begint.",
      where: () => box.querySelector('[data-do="check"][data-state="open"]') },
    { title: "Open de rusttimer", how: "Tik op de balk onderaan. Daar maak je je rust korter of langer.",
      where: () => rest },
    { title: "Sla een set over", how: "Tik op een groen vinkje. Het wordt een rood kruis: bewust overgeslagen.",
      where: () => box.querySelector('[data-do="check"][data-state="done"]') },
    { title: "Maak een set weer leeg", how: "Hou een vinkje of een kruis even ingedrukt.",
      where: () => box.querySelector('[data-do="check"]:not([data-state="open"])') },
    { title: "Neem over wat je vorige keer deed", how: "Tik op de cijfers onder Vorige. Zo kan je ze nog aanpassen voor je afvinkt.",
      where: () => box.querySelector('.d-row:not(.settled) [data-do="previous"]') },
    { title: "Kies wat voor set het is", how: "Tik op het nummer van een set en kies bijvoorbeeld Dropset.",
      where: () => box.querySelector('[data-do="type"]') },
    { title: "Verwijder een set", how: "Veeg een set naar links. Met een toetsenbord: kies een set en druk op Delete.",
      where: () => box.querySelector(".d-row:last-of-type") },
    { title: "Open een andere oefening", how: "Tik op een oefening die dicht is. De andere klapt dicht.",
      where: () => box.querySelector(".d-exercise.open + .d-exercise, .d-exercise:not(.open)") },
    { title: "Verander de volgorde", how: "Sleep een oefening aan de zes puntjes. Met een toetsenbord: pijltje omhoog of omlaag.",
      where: () => box.querySelector(".d-grip") },
  ];

  function did(index) {
    if (task !== index) return;
    task++;
    drawTask();
  }

  function drawTask() {
    const steps = document.getElementById("d-steps");
    steps.innerHTML = TASKS.map((t, i) =>
      `<li class="${i < task ? "done" : i === task ? "now" : ""}"${i === task ? ' aria-current="step"' : ""}>` +
      `<strong>${t.title}</strong>${i === task ? `<span>${t.how}</span>` : ""}</li>`).join("");
    const over = task >= TASKS.length;
    document.getElementById("d-count").textContent =
      over ? "Alles geprobeerd. Je kent de workout nu." : `Opdracht ${task + 1} van ${TASKS.length}`;
    document.getElementById("d-skip").hidden = over;
    if (task === 1 && !restEnd) startRest();
    point();
  }

  function point() {
    box.querySelectorAll(".point").forEach((e) => e.classList.remove("point"));
    const target = task < TASKS.length && TASKS[task].where();
    if (target) target.classList.add("point");
  }

  const number = (n) => String(n).replace(".", ",");
  const CHECK = { done: "M5 12.5l4.5 4.5L19 7.5", skipped: "M7 7l10 10M17 7L7 17", open: "" };
  const STATE = { done: "gedaan", skipped: "overgeslagen", open: "nog te doen" };

  function rowHtml(set, label) {
    const settled = set.state !== "open";
    const field = (kind, value, previous, name) => settled
      ? `<span class="d-value">${value === "" ? "-" : number(value)}</span>`
      : `<input data-field="${kind}" data-id="${set.id}" inputmode="decimal" autocomplete="off" maxlength="5" value="${number(value)}" placeholder="${number(previous)}" aria-label="${name}, set ${label}">`;
    return `<div class="d-row ${settled ? "settled" : ""}" data-id="${set.id}" tabindex="0" role="group" aria-label="Set ${label}, ${STATE[set.state]}">
      <button class="d-number ${set.type}" data-do="type" data-id="${set.id}" aria-label="Set ${label}, soort: ${TYPES[set.type][0]}">${label}</button>
      <button class="d-previous" data-do="previous" data-id="${set.id}" aria-label="Vorige keer ${number(set.previous[0])} kilo, ${set.previous[1]} keer. Overnemen">${number(set.previous[0])} × ${set.previous[1]}</button>
      ${field("kg", set.kg, set.previous[0], "Kilo")}${field("reps", set.reps, set.previous[1], "Keer")}
      <button class="d-check ${set.state}" data-do="check" data-state="${set.state}" data-id="${set.id}" aria-label="Set ${label}: ${STATE[set.state]}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="${CHECK[set.state]}"/></svg></button>
    </div>`;
  }

  function subtitle(e) {
    const left = e.sets.filter((s) => s.state === "open").length;
    if (!e.sets.length) return "Geen sets";
    if (!left) return `<span class="good">${e.sets.filter((s) => s.state === "done").length} sets gedaan</span>`;
    return `${e.sets.length} sets, ${number(e.sets[0].previous[0])} kg`;
  }

  function draw() {
    // Drawing afresh must not take the keyboard's place away.
    const at = document.activeElement;
    const key = at && box.contains(at) && at.dataset.id
      ? `[data-id="${at.dataset.id}"]${at.dataset.do ? `[data-do="${at.dataset.do}"]` : ".d-row"}` : null;

    list.innerHTML = exercises.map((e, i) => {
      let count = 0;
      const rows = e.sets.map((s) => rowHtml(s, TYPES[s.type][1] || String(++count))).join("");
      const now = e === open;
      return `<div class="d-exercise ${now ? "open" : ""}" data-index="${i}">
        <div class="d-head"><button class="d-grip" aria-label="${e.name} verplaatsen"><svg viewBox="0 0 12 18" aria-hidden="true"><path d="M3 3h.01M9 3h.01M3 9h.01M9 9h.01M3 15h.01M9 15h.01"/></svg></button>
        <button class="d-name" data-do="open" aria-expanded="${now}"><strong>${e.name}</strong><small>${subtitle(e)}</small></button></div>
        ${now ? `<div class="d-body"><div class="d-cols" aria-hidden="true"><span>Set</span><span>Vorige</span><span>Kg</span><span>Keer</span><span></span></div>${rows}
        <button class="d-add" data-do="add">Set toevoegen</button></div>` : ""}
      </div>`;
    }).join("");

    const all = exercises.flatMap((e) => e.sets);
    document.getElementById("d-total").textContent =
      `${all.filter((s) => s.state === "done").length} van ${all.filter((s) => s.state !== "skipped").length} sets`;
    if (key) { const again = box.querySelector(key); if (again) again.focus({ preventScroll: true }); }
    point();
  }

  const find = (id) => exercises.flatMap((e) => e.sets).find((s) => s.id === Number(id));

  function show(text, action) {
    undo = action || null;
    message.querySelector("span").textContent = text;
    message.querySelector("button").hidden = !action;
    message.hidden = false;
    clearTimeout(show.timer);
    show.timer = setTimeout(() => { message.hidden = true; }, 5000);
  }

  function check(set) {
    if (set.state === "open") {
      if (set.kg === "") set.kg = set.previous[0];
      if (set.reps === "") set.reps = set.previous[1];
      set.state = "done";
      startRest();
      if (open.sets.every((s) => s.state !== "open")) {
        const next = exercises.find((e) => e.sets.some((s) => s.state === "open"));
        // Not while someone still has something to try on this one.
        if (next && (task < 2 || task > 6)) open = next;
      }
      draw();
      did(0);
    } else if (set.state === "done") {
      set.state = "skipped"; draw(); did(2);
    } else {
      set.state = "open"; draw();
    }
  }

  function clear(set) {
    if (set.state === "open") return;
    set.state = "open"; draw(); did(3);
  }

  function remove(set) {
    const e = exercises.find((x) => x.sets.includes(set));
    const index = e.sets.indexOf(set);
    e.sets.splice(index, 1);
    draw();
    show("Set verwijderd", () => { e.sets.splice(index, 0, set); draw(); });
    did(6);
  }

  function chooseType(set) {
    sheet.innerHTML = `<div class="d-panel"><h3>Soort set</h3>${Object.entries(TYPES).map(([key, t]) =>
      `<button data-type="${key}" aria-pressed="${set.type === key}"><strong>${t[0]}</strong><small>${t[2]}</small></button>`).join("")}</div>`;
    sheet.hidden = false;
    sheet.querySelector("button").focus({ preventScroll: true });
    sheet.onclick = (event) => {
      const pick = event.target.closest("[data-type]");
      if (pick) set.type = pick.dataset.type;
      else if (event.target.closest(".d-panel")) return;
      sheet.hidden = true;
      draw();
      if (pick) did(5);
    };
  }

  // Resting.
  const clock = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
  const left = () => Math.max(0, Math.round((restEnd - Date.now()) / 1000));

  function startRest() {
    restLength = REST;
    restEnd = Date.now() + REST * 1000;
    tick();
  }

  function tick() {
    clearTimeout(tick.timer);
    rest.hidden = !restEnd;
    if (!restEnd) return;
    const seconds = left();
    rest.querySelector("strong").textContent = seconds ? clock(seconds) : "Rust voorbij";
    rest.style.setProperty("--part", seconds / restLength);
    const big = sheet.querySelector(".d-clock");
    if (big) big.textContent = clock(seconds);
    if (seconds) tick.timer = setTimeout(tick, 500);
  }

  function bigTimer() {
    sheet.innerHTML = `<div class="d-panel d-timer"><h3>Rust</h3><div class="d-clock">${clock(left())}</div>
      <div><button data-more="-15">15 s minder</button><button data-more="15">15 s meer</button></div>
      <button class="d-close">Sluiten</button></div>`;
    sheet.hidden = false;
    sheet.querySelector(".d-close").focus({ preventScroll: true });
    did(1);
    sheet.onclick = (event) => {
      const more = event.target.closest("[data-more]");
      if (more) {
        const seconds = Math.max(0, left() + Number(more.dataset.more));
        restLength = Math.max(restLength, seconds, 1);
        restEnd = Date.now() + seconds * 1000;
        tick();
      } else if (event.target.closest(".d-close") || !event.target.closest(".d-panel")) {
        sheet.hidden = true;
      }
    };
  }

  rest.addEventListener("click", bigTimer);
  message.querySelector("button").addEventListener("click", () => {
    if (undo) undo();
    message.hidden = true;
  });

  // A tap, a hold and a swipe all start with the same finger down.
  let touch = null;
  let swallow = false;

  list.addEventListener("pointerdown", (event) => {
    swallow = false;
    const grip = event.target.closest(".d-grip");
    if (grip) return drag(event, grip.closest(".d-exercise"));
    const row = event.target.closest(".d-row");
    if (!row || event.button) return;
    const box = event.target.closest('[data-do="check"]');
    touch = { row, x: event.clientX, y: event.clientY, id: event.pointerId, moved: 0 };
    if (box) touch.hold = setTimeout(() => {
      swallow = true;
      touch = null;
      clear(find(box.dataset.id));
    }, 500);
  });

  window.addEventListener("pointermove", (event) => {
    if (!touch || event.pointerId !== touch.id) return;
    const dx = event.clientX - touch.x;
    if (Math.abs(dx) > 8 || Math.abs(event.clientY - touch.y) > 8) clearTimeout(touch.hold);
    if (dx > -8 && !touch.moved) return;
    touch.moved = Math.min(0, dx);
    swallow = true;
    touch.row.style.transition = "none";
    touch.row.style.transform = `translateX(${touch.moved}px)`;
  });

  function lift(event) {
    if (!touch || event.pointerId !== touch.id) return;
    const { row, moved, hold } = touch;
    clearTimeout(hold);
    touch = null;
    if (!moved) return;
    row.style.transition = "";
    if (event.type === "pointerup" && -moved > row.offsetWidth * 0.35) remove(find(row.dataset.id));
    else row.style.transform = "";
  }
  window.addEventListener("pointerup", lift);
  window.addEventListener("pointercancel", lift);
  list.addEventListener("contextmenu", (event) => {
    if (event.target.closest('[data-do="check"]')) event.preventDefault();
  });

  // The neighbours move around the one being dragged, so the finger never
  // loses what it holds.
  function drag(event, item) {
    if (event.button) return;
    const id = event.pointerId;
    list.classList.add("dragging");
    item.classList.add("held");
    let moved = false;
    const move = (e) => {
      if (e.pointerId !== id) return;
      const before = item.previousElementSibling;
      const after = item.nextElementSibling;
      const middle = (n) => { const r = n.getBoundingClientRect(); return r.top + r.height / 2; };
      if (before && e.clientY < middle(before)) { item.after(before); moved = true; }
      else if (after && e.clientY > middle(after)) { item.before(after); moved = true; }
    };
    const end = (e) => {
      if (e.pointerId !== id) return;
      window.removeEventListener("pointermove", move);
      window.removeEventListener("pointerup", end);
      window.removeEventListener("pointercancel", end);
      exercises = [...list.children].map((n) => exercises[Number(n.dataset.index)]);
      list.classList.remove("dragging");
      draw();
      if (moved) did(8);
    };
    window.addEventListener("pointermove", move);
    window.addEventListener("pointerup", end);
    window.addEventListener("pointercancel", end);
  }

  list.addEventListener("click", (event) => {
    if (swallow) { swallow = false; return; }
    const button = event.target.closest("[data-do]");
    if (!button) return;
    const set = button.dataset.id && find(button.dataset.id);
    switch (button.dataset.do) {
      case "check": return check(set);
      case "type": return chooseType(set);
      case "previous":
        if (set.state !== "open") return;
        [set.kg, set.reps] = set.previous;
        draw();
        return did(4);
      case "add": {
        const last = open.sets[open.sets.length - 1];
        open.sets.push({ id: nextId++, previous: last ? [...last.previous] : [20, 8], type: "normal", kg: "", reps: "", state: "open" });
        return draw();
      }
      case "open": {
        const e = exercises[Number(button.closest(".d-exercise").dataset.index)];
        if (e === open) return show("In de app zie je nu hoe je de oefening uitvoert");
        open = e;
        draw();
        return did(7);
      }
    }
  });

  list.addEventListener("input", (event) => {
    const set = event.target.dataset.id && find(event.target.dataset.id);
    if (!set) return;
    const value = event.target.value.replace(",", ".").replace(/[^0-9.]/g, "");
    set[event.target.dataset.field] = value === "" || isNaN(Number(value)) ? "" : Number(value);
  });

  list.addEventListener("keydown", (event) => {
    if (event.key === "Delete" && event.target.matches(".d-row, .d-row button")) {
      remove(find(event.target.closest(".d-row").dataset.id));
    }
    const step = { ArrowUp: -1, ArrowDown: 1 }[event.key];
    if (step && event.target.matches(".d-grip")) {
      event.preventDefault();
      const from = Number(event.target.closest(".d-exercise").dataset.index);
      const to = from + step;
      if (to < 0 || to >= exercises.length) return;
      exercises.splice(to, 0, exercises.splice(from, 1)[0]);
      draw();
      list.children[to].querySelector(".d-grip").focus();
      said.textContent = `${exercises[to].name} staat nu op plaats ${to + 1}`;
      did(8);
    }
  });

  box.addEventListener("keydown", (event) => {
    if (event.key === "Escape") sheet.hidden = true;
  });
  document.getElementById("d-skip").addEventListener("click", () => did(task));
  document.getElementById("d-reset").addEventListener("click", reset);

  box.hidden = false;
  reset();
})();
