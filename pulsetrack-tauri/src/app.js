(function () {
  const { todayStr, loadState, saveState, setWindowOrientation, calcExactAge, calcHealth, defaultState } = window.PTStore;

  const MONTHS_RU = ['Янв', 'Фев', 'Мар', 'Апр', 'Май', 'Июн', 'Июл', 'Авг', 'Сен', 'Окт', 'Ноя', 'Дек'];
  const MONTHS_GEN = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];
  const WD_SHORT = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

  const SLEEP_COLORS = {
    red: { label: '< 6 ч', color: '#EF4444' },
    yellow: { label: '6–7 ч', color: '#FACC15' },
    lime: { label: '7–8 ч', color: '#84CC16' },
    green: { label: '8+ ч', color: '#16A34A' },
  };

  let state = null;
  let activeTab = 'today';
  let selYear = new Date().getFullYear();
  let selMonth = new Date().getMonth() + 1;
  let selectedDate = todayStr();
  let habitsView = 'cards'; // 'cards' | 'year'
  let sportMode = 'log'; // 'log' | 'session' | 'programs'
  let activeSession = [];
  let sessionSec = 0;
  let restSec = 0;
  let sessionTimer = null;
  let restTimer = null;

  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (m) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[m]));

  function toast(msg) {
    const host = $('toast-host');
    const el = document.createElement('div');
    el.className = 'toast';
    el.textContent = msg;
    host.appendChild(el);
    setTimeout(() => el.remove(), 3500);
  }

  function showModal(html) {
    $('modal-card').innerHTML = html;
    $('modal-backdrop').classList.remove('hidden');
  }

  function closeModal() {
    $('modal-backdrop').classList.add('hidden');
  }

  function showInfo(title, summary, tips = []) {
    showModal(`
      <div class="card-head">
        <h3>! ${esc(title)}</h3>
        <button class="btn" id="m-close">Закрыть</button>
      </div>
      <p style="line-height:1.5;margin-bottom:12px">${esc(summary)}</p>
      ${tips.length ? `<ul style="padding-left:18px;line-height:1.55;color:var(--ink-2)">${tips.map((t) => `<li>${esc(t)}</li>`).join('')}</ul>` : ''}
    `);
    $('m-close').onclick = closeModal;
  }

  function persist() {
    saveState(state);
  }

  function applyThemeAndScale() {
    document.documentElement.setAttribute('data-theme', state.theme || 'dark');
    document.documentElement.style.setProperty('--ui-scale', String(state.uiScale || 1));
  }

  function updateDockPill() {
    const dock = $('floating-dock');
    const pill = $('dock-pill-bg');
    const activeBtn = dock.querySelector('.dock-btn.active');
    if (!activeBtn) {
      pill.style.width = '0px';
      return;
    }
    pill.style.width = `${activeBtn.offsetWidth}px`;
    pill.style.transform = `translateX(${activeBtn.offsetLeft - 5}px)`;
  }

  function setTab(tab) {
    activeTab = tab;
    document.querySelectorAll('.dock-btn').forEach((b) => {
      b.classList.toggle('active', b.dataset.tab === tab);
    });
    updateDockPill();
    render();
  }

  // ==================== SVG VISUAL COMPONENTS ====================
  function svgRadialTickGauge(score, label = 'из 100') {
    const total = 48;
    const onCount = Math.round((Math.max(0, Math.min(100, score)) / 100) * total);
    const activeColor = score >= 70 ? 'var(--good)' : score >= 40 ? 'var(--accent)' : 'var(--warn)';
    let lines = '';
    for (let i = 0; i < total; i++) {
      const a = (-Math.PI / 2) + (2 * Math.PI * i) / total;
      const x1 = 60 + 42 * Math.cos(a);
      const y1 = 60 + 42 * Math.sin(a);
      const x2 = 60 + 53 * Math.cos(a);
      const y2 = 60 + 53 * Math.sin(a);
      const on = i < onCount;
      lines += `<line x1="${x1.toFixed(1)}" y1="${y1.toFixed(1)}" x2="${x2.toFixed(1)}" y2="${y2.toFixed(1)}" stroke="${on ? activeColor : 'var(--well)'}" stroke-width="${on ? 2.5 : 1.7}" stroke-linecap="round"/>`;
    }
    return `
      <svg width="120" height="120" viewBox="0 0 120 120">
        ${lines}
        <text x="60" y="61" text-anchor="middle" fill="currentColor" font-size="28" font-weight="700">${score}</text>
        <text x="60" y="77" text-anchor="middle" fill="var(--muted)" font-size="10.5">${esc(label)}</text>
      </svg>`;
  }

  function svgWaterGlass(pct) {
    const p = Math.max(0, Math.min(1, pct));
    const fillH = Math.round(78 * p);
    const y = 88 - fillH;
    return `
      <svg width="64" height="96" viewBox="0 0 64 96">
        <defs>
          <clipPath id="glass-clip">
            <path d="M10 8 L54 8 L48 88 Q32 93 16 88 Z"/>
          </clipPath>
        </defs>
        <path d="M10 8 L54 8 L48 88 Q32 93 16 88 Z" fill="rgba(255,255,255,0.06)" stroke="rgba(255,255,255,0.42)" stroke-width="1.8"/>
        ${p > 0.01 ? `<g clip-path="url(#glass-clip)"><rect x="4" y="${y}" width="56" height="${fillH + 10}" fill="rgba(96,165,250,0.75)"/><path d="M4 ${y} Q18 ${y - 4} 32 ${y} T60 ${y} L60 96 L4 96 Z" fill="rgba(147,197,253,0.85)"/></g>` : ''}
        <line x1="16" y1="16" x2="20" y2="80" stroke="rgba(255,255,255,0.28)" stroke-width="2.2" stroke-linecap="round"/>
      </svg>`;
  }

  function svgDualBody(scores) {
    const c = (v, hex) => (v > 0.02 ? hex : 'var(--well)');
    const op = (v) => (v > 0.02 ? (0.45 + Math.min(0.5, v * 0.45)).toFixed(2) : '1');
    const fig = (isBack) => `
      <g transform="translate(${isBack ? 92 : 0},0)">
        <ellipse cx="42" cy="14" rx="10" ry="11" fill="var(--well)" stroke="var(--glass-border)" stroke-width="1.2"/>
        <path d="M22 30 Q42 25 62 30 L57 58 L27 58 Z" fill="${isBack ? c(scores.arms, '#60a5fa') : c(scores.chest, '#f87171')}" fill-opacity="${op(isBack ? scores.arms : scores.chest)}" stroke="var(--glass-border)" stroke-width="1.2"/>
        <path d="M27 60 L57 60 L54 88 Q42 93 30 88 Z" fill="${c(scores.core, '#34d399')}" fill-opacity="${op(scores.core)}" stroke="var(--glass-border)" stroke-width="1.2"/>
        <path d="M20 31 L12 38 L8 82 L15 83 L21 52 Z" fill="${c(scores.arms, '#60a5fa')}" fill-opacity="${op(scores.arms)}" stroke="var(--glass-border)" stroke-width="1.1"/>
        <path d="M64 31 L72 38 L76 82 L69 83 L63 52 Z" fill="${c(scores.arms, '#60a5fa')}" fill-opacity="${op(scores.arms)}" stroke="var(--glass-border)" stroke-width="1.1"/>
        <path d="M29 91 L40 93 L38 148 L29 148 L25 115 Z" fill="${c(scores.legs, '#fbbf24')}" fill-opacity="${op(scores.legs)}" stroke="var(--glass-border)" stroke-width="1.2"/>
        <path d="M55 91 L44 93 L46 148 L55 148 L59 115 Z" fill="${c(scores.legs, '#fbbf24')}" fill-opacity="${op(scores.legs)}" stroke="var(--glass-border)" stroke-width="1.2"/>
        <text x="42" y="164" text-anchor="middle" fill="var(--muted)" font-size="10">${isBack ? 'Спина' : 'Перед'}</text>
      </g>`;
    return `<svg width="176" height="170" viewBox="0 0 176 170">${fig(false)}${fig(true)}</svg>`;
  }

  function muscleScores() {
    const s = { chest: 0, arms: 0, core: 0, legs: 0 };
    for (const w of state.workouts) {
      const n = w.exercise.toLowerCase();
      if (n.includes('отжим') || n.includes('жим') || n.includes('брусь')) s.chest += 0.25;
      if (n.includes('подтяг') || n.includes('тяг') || n.includes('бицепс')) s.arms += 0.25;
      if (n.includes('пресс') || n.includes('план')) s.core += 0.25;
      if (n.includes('присед') || n.includes('бег') || n.includes('станов')) s.legs += 0.25;
    }
    return s;
  }

  function hoursToSleepLevel(h) {
    if (h < 6) return 'red';
    if (h < 7) return 'yellow';
    if (h < 8) return 'lime';
    return 'green';
  }

  function render() {
    const main = $('main-view');
    $('month-label').textContent = `${MONTHS_RU[selMonth - 1]} ${selYear}`;

    if (activeTab === 'today') main.innerHTML = renderToday();
    if (activeTab === 'calendar') main.innerHTML = renderCalendar();
    if (activeTab === 'habits') main.innerHTML = renderHabits();
    if (activeTab === 'sleep') main.innerHTML = renderSleep();
    if (activeTab === 'sport') main.innerHTML = renderSport();
    if (activeTab === 'nutrition') main.innerHTML = renderNutrition();
    if (activeTab === 'metrics') main.innerHTML = renderMetrics();
    if (activeTab === 'summary') main.innerHTML = renderSummary();
    if (activeTab === 'settings') main.innerHTML = renderSettings();

    bindCurrentTabEvents();
  }

  // ==================== 1. TODAY BENTO (1:1 Reference Style) ====================
  function renderToday() {
    const today = todayStr();
    const waterMl = state.waterLogs[today] || 0;
    const waterPct = Math.min(1, waterMl / (state.profile.waterGoalMl || 2500));
    const steps = state.stepsLogs[today] || 0;
    const stepsGoal = state.profile.stepsGoal || 10000;
    const stepsPct = Math.min(1, steps / stepsGoal);
    const sleep = state.sleepLogs[today];
    const sleepHours = sleep ? sleep.hours : 7.5;
    const doneHabits = state.habitLogs[today] || [];
    const habitPct = state.habits.length ? doneHabits.length / state.habits.length : 0;
    const todayTasks = state.tasks.filter((t) => t.date === today);
    const readiness = Math.round(((habitPct + waterPct + stepsPct + (sleep ? 1 : 0.6)) / 4) * 100);
    const greet = state.profile.name ? `Привет, ${esc(state.profile.name)}` : 'Готовность дня';
    const mScores = muscleScores();

    const dayFood = state.foodLogs.filter((f) => f.date === today);
    const kcal = Math.round(dayFood.reduce((a, b) => a + b.kcal, 0));

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">${greet}</h1>
              <button class="info-btn" data-info="today">!</button>
            </div>
            <div class="page-sub">${today} · ${doneHabits.length}/${state.habits.length} привычек · ${kcal} ккал</div>
          </div>
          <div class="chip-group">
            <span class="chip active">Liquid Glass OS</span>
          </div>
        </div>

        <div class="bento-grid">
          <!-- Readiness Gauge Card (Reference 132747) -->
          <div class="glass-card span-4">
            <div class="card-head">
              <span class="card-eyebrow">Готовность дня</span>
              <span class="muted">${readiness >= 70 ? 'Высокая' : 'В процессе'}</span>
            </div>
            <div class="row" style="justify-content:space-between">
              ${svgRadialTickGauge(readiness, 'из 100')}
              <div class="grow">
                <div class="meter-row"><div class="meter-label"><span>Привычки</span><span>${Math.round(habitPct * 100)}%</span></div><div class="meter-track"><div class="meter-fill" style="width:${Math.round(habitPct * 100)}%"></div></div></div>
                <div class="meter-row"><div class="meter-label"><span>Вода</span><span>${Math.round(waterPct * 100)}%</span></div><div class="meter-track"><div class="meter-fill" style="width:${Math.round(waterPct * 100)}%;background:var(--accent)"></div></div></div>
                <div class="meter-row"><div class="meter-label"><span>Шаги</span><span>${Math.round(stepsPct * 100)}%</span></div><div class="meter-track"><div class="meter-fill" style="width:${Math.round(stepsPct * 100)}%;background:var(--accent-2)"></div></div></div>
              </div>
            </div>
          </div>

          <!-- Water + Sleep Dial Card (Reference 132826) -->
          <div class="glass-card span-5">
            <div class="card-head">
              <span class="card-eyebrow">Вода и Сон</span>
              <span class="muted">${sleep ? `${sleep.hours.toFixed(1)} ч` : 'Не отмечен'}</span>
            </div>
            <div class="row" style="gap:16px">
              ${svgWaterGlass(waterPct)}
              <div class="grow">
                <div class="big-num" style="font-size:24px">${waterMl} мл</div>
                <div class="muted" style="margin-bottom:8px">из ${state.profile.waterGoalMl} мл</div>
                <div class="row">
                  <button class="btn btn-primary" data-water="250">+250</button>
                  <button class="btn" data-water="500">+500</button>
                  <button class="btn" data-water="-250">-250</button>
                </div>
              </div>
            </div>
            <hr style="border:none;border-top:1px solid var(--glass-border);margin:14px 0"/>
            <div class="row" style="justify-content:space-between">
              <span style="font-weight:600">Сон за ночь: <strong id="sleep-dial-val">${sleepHours.toFixed(1)} ч</strong></span>
              <span class="muted" style="color:${SLEEP_COLORS[hoursToSleepLevel(sleepHours)].color}">${SLEEP_COLORS[hoursToSleepLevel(sleepHours)].label}</span>
            </div>
            <input type="range" id="sleep-dial-slider" min="4" max="11" step="0.5" value="${sleepHours}" style="width:100%;margin-top:8px;padding:0"/>
          </div>

          <!-- Contrast Light/Dark Steps Card (Reference 132747) -->
          <div class="glass-card contrast span-3">
            <div class="card-head">
              <span class="card-eyebrow">Шаги сегодня</span>
            </div>
            <div style="text-align:center;margin:8px 0">
              <div class="big-num">${(steps / 1000).toFixed(1)}k</div>
              <div class="muted">цель ${(stepsGoal / 1000).toFixed(1)}k</div>
            </div>
            <div class="row" style="justify-content:center;margin-top:12px">
              <button class="btn" data-steps="1000">+1 000</button>
              <button class="btn" data-steps="-1000">-1 000</button>
            </div>
          </div>

          <!-- Top Habits & Tasks -->
          <div class="glass-card span-7">
            <div class="card-head">
              <span class="card-eyebrow">Фокус дня</span>
              <button class="btn" id="goto-habits">Все привычки (${state.habits.length}) →</button>
            </div>
            <div class="row" style="margin-bottom:12px">
              <input class="grow" id="quick-task-input" placeholder="Быстрая задача на сегодня..." />
              <button class="btn btn-primary" id="quick-task-add">Добавить</button>
            </div>
            ${state.habits.slice(0, 6).map((h) => {
              const done = doneHabits.includes(h.id);
              return `<div class="list-item ${done ? 'done' : ''}" data-toggle-habit="${h.id}">
                <div class="check-dot">${done ? '✓' : ''}</div>
                <span class="item-title">${esc(h.name)}</span>
                <span class="muted">${esc(h.category)}</span>
              </div>`;
            }).join('')}
            ${todayTasks.slice(0, 4).map((t) => `
              <div class="list-item ${t.done ? 'done' : ''}" data-toggle-task="${t.id}">
                <div class="check-dot">${t.done ? '✓' : ''}</div>
                <span class="item-title">${t.startTime ? `<strong>${esc(t.startTime)}</strong> ` : ''}${esc(t.title)}</span>
                <span class="muted">Задача</span>
              </div>`).join('')}
          </div>

          <!-- Dual Body Muscle Heatmap (Reference 132758) -->
          <div class="glass-card span-5">
            <div class="card-head">
              <span class="card-eyebrow">Активность мышц</span>
              <button class="btn" id="goto-sport">Спорт →</button>
            </div>
            <div class="row" style="justify-content:center;gap:18px">
              ${svgDualBody(mScores)}
              <div class="col" style="gap:6px">
                <span class="muted">● Грудь: ${Math.min(100, Math.round(mScores.chest * 100))}%</span>
                <span class="muted">● Спина/Руки: ${Math.min(100, Math.round(mScores.arms * 100))}%</span>
                <span class="muted">● Кор: ${Math.min(100, Math.round(mScores.core * 100))}%</span>
                <span class="muted">● Ноги: ${Math.min(100, Math.round(mScores.legs * 100))}%</span>
                <button class="btn" id="open-ai-coach" style="margin-top:8px">✨ ИИ-коуч</button>
              </div>
            </div>
          </div>
        </div>
      </div>`;
  }

  // ==================== 2. CALENDAR + TODOIST ====================
  function renderCalendar() {
    const first = new Date(selYear, selMonth - 1, 1);
    const days = new Date(selYear, selMonth, 0).getDate();
    const lead = (first.getDay() + 6) % 7;
    const today = todayStr();
    const dayTasks = state.tasks.filter((t) => t.date === selectedDate);

    let cells = '';
    for (let i = 0; i < lead; i++) cells += '<div></div>';
    for (let d = 1; d <= days; d++) {
      const key = `${selYear}-${String(selMonth).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
      const list = state.tasks.filter((t) => t.date === key);
      const sl = state.sleepLogs[key];
      cells += `
        <div class="cal-cell ${key === selectedDate ? 'selected' : ''} ${key === today ? 'today' : ''}" data-cal-day="${key}">
          <div class="row" style="justify-content:space-between">
            <strong style="font-size:12px">${d}</strong>
            ${sl ? `<span style="width:7px;height:7px;border-radius:50%;background:${SLEEP_COLORS[sl.level].color}"></span>` : ''}
          </div>
          ${list.slice(0, 2).map((t) => `<div class="cal-pill" style="background:${t.done ? 'var(--good-soft)' : 'rgba(96,165,250,0.2)'}">${esc(t.startTime ? `${t.startTime} ` : '')}${esc(t.title)}</div>`).join('')}
        </div>`;
    }

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">Календарь</h1>
              <button class="info-btn" data-info="calendar">!</button>
            </div>
            <div class="page-sub">События со временем, приоритеты Todoist и совместимость с Google Calendar (.ics)</div>
          </div>
          <button class="btn btn-primary" id="cal-add-event-btn">+ Добавить мероприятие</button>
        </div>

        <div class="bento-grid">
          <div class="glass-card span-8">
            <div class="cal-grid" style="margin-bottom:8px">${WD_SHORT.map((w) => `<div class="muted" style="text-align:center;font-weight:700">${w}</div>`).join('')}</div>
            <div class="cal-grid">${cells}</div>
          </div>

          <div class="glass-card span-4">
            <div class="card-head">
              <h3>${selectedDate}</h3>
              <button class="btn" id="cal-export-ics">Экспорт .ics</button>
            </div>
            <div class="row" style="margin-bottom:12px">
              <input class="grow" id="cal-quick-input" placeholder="Быстрая задача..." />
              <button class="btn btn-primary" id="cal-quick-btn">+</button>
            </div>
            ${dayTasks.length === 0 ? '<p class="muted">Свободный день — задач нет.</p>' : dayTasks.map((t) => `
              <div class="list-item ${t.done ? 'done' : ''}">
                <div class="check-dot" data-toggle-task="${t.id}">${t.done ? '✓' : ''}</div>
                <div class="grow">
                  <div class="item-title">${t.startTime ? `<strong>${esc(t.startTime)}</strong> ` : ''}${esc(t.title)}</div>
                  <div class="muted">Приоритет ${t.priority || 2}${t.label ? ` · ${esc(t.label)}` : ''}</div>
                </div>
                <button class="icon-mini" data-del-task="${t.id}">✕</button>
              </div>`).join('')}
          </div>
        </div>
      </div>`;
  }

  // ==================== 3. HABITS + 365 GRID PER HABIT ====================
  function renderHabits() {
    const today = todayStr();
    const yearStart = new Date(selYear, 0, 1);
    const offset = (yearStart.getDay() + 6) % 7;
    const gridStart = new Date(yearStart);
    gridStart.setDate(yearStart.getDate() - offset);

    const buildGrid = (habitId) => {
      let cols = '';
      for (let w = 0; w < 53; w++) {
        let col = '';
        for (let r = 0; r < 7; r++) {
          const d = new Date(gridStart);
          d.setDate(gridStart.getDate() + w * 7 + r);
          if (d.getFullYear() !== selYear) {
            col += '<div style="width:14px;height:14px"></div>';
            continue;
          }
          const key = d.toISOString().slice(0, 10);
          const done = (state.habitLogs[key] || []).includes(habitId);
          col += `<div class="heatmap-cell ${key === today ? 'today' : ''}" style="${done ? 'background:#22a055' : ''}" data-habit-cell="${habitId}|${key}" title="${key}"></div>`;
        }
        cols += `<div class="heatmap-col">${col}</div>`;
      }
      return `<div class="heatmap-scroll"><div class="heatmap-grid">${cols}</div></div>`;
    };

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">Привычки</h1>
              <button class="info-btn" data-info="habits">!</button>
            </div>
            <div class="page-sub">Карточки и отдельная зелёная сетка 365 дней для каждой привычки</div>
          </div>
          <div class="chip-group">
            <button class="chip ${habitsView === 'cards' ? 'active' : ''}" data-hview="cards">Карточки</button>
            <button class="chip ${habitsView === 'year' ? 'active' : ''}" data-hview="year">Сетка 365</button>
          </div>
        </div>

        <div class="glass-card" style="margin-bottom:16px">
          <div class="row">
            <input class="grow" id="new-habit-name" placeholder="Новая привычка..." />
            <select id="new-habit-cat">${state.habitCategories.map((c) => `<option value="${esc(c)}">${esc(c)}</option>`).join('')}</select>
            <button class="btn" id="add-cat-btn">+ Категория</button>
            <button class="btn btn-primary" id="add-habit-btn">Добавить</button>
          </div>
        </div>

        ${state.habits.map((h) => {
          const doneToday = (state.habitLogs[today] || []).includes(h.id);
          return `
            <div class="glass-card" style="margin-bottom:12px">
              <div class="card-head">
                <div class="row">
                  <div class="check-dot" style="${doneToday ? 'background:var(--good);border-color:var(--good)' : ''}" data-toggle-habit="${h.id}">${doneToday ? '✓' : ''}</div>
                  <div>
                    <strong>${esc(h.name)}</strong>
                    <div class="muted">${esc(h.category)}</div>
                  </div>
                </div>
                <button class="btn btn-danger" data-del-habit="${h.id}">Удалить</button>
              </div>
              ${habitsView === 'year' ? buildGrid(h.id) : ''}
            </div>`;
        }).join('')}
      </div>`;
  }

  // ==================== 4. SLEEP 365 ====================
  function renderSleep() {
    const today = todayStr();
    const yearStart = new Date(selYear, 0, 1);
    const offset = (yearStart.getDay() + 6) % 7;
    const gridStart = new Date(yearStart);
    gridStart.setDate(yearStart.getDate() - offset);

    let cols = '';
    for (let w = 0; w < 53; w++) {
      let col = '';
      for (let r = 0; r < 7; r++) {
        const d = new Date(gridStart);
        d.setDate(gridStart.getDate() + w * 7 + r);
        if (d.getFullYear() !== selYear) {
          col += '<div style="width:14px;height:14px"></div>';
          continue;
        }
        const key = d.toISOString().slice(0, 10);
        const sl = state.sleepLogs[key];
        col += `<div class="heatmap-cell ${key === today ? 'today' : ''}" style="${sl ? `background:${SLEEP_COLORS[sl.level].color}` : ''}" data-sleep-cell="${key}" title="${key}"></div>`;
      }
      cols += `<div class="heatmap-col">${col}</div>`;
    }

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">Сон 365</h1>
              <button class="info-btn" data-info="sleep">!</button>
            </div>
            <div class="page-sub">Нажмите на любой день сетки, чтобы выбрать цвет сна за ${selYear} год</div>
          </div>
          <button class="btn btn-primary" data-sleep-cell="${today}">Отметить сегодня</button>
        </div>

        <div class="glass-card">
          <div class="row" style="margin-bottom:14px;gap:14px">
            ${Object.entries(SLEEP_COLORS).map(([k, v]) => `<span class="muted"><span style="display:inline-block;width:11px;height:11px;border-radius:3px;background:${v.color}"></span> ${v.label}</span>`).join('')}
          </div>
          <div class="heatmap-scroll"><div class="heatmap-grid">${cols}</div></div>
        </div>
      </div>`;
  }

  // ==================== 5. SPORT (SHAGULIN + DUAL BODY) ====================
  function renderSport() {
    const mScores = muscleScores();
    const fmt = (s) => `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">Спорт</h1>
              <button class="info-btn" data-info="sport">!</button>
            </div>
            <div class="page-sub">Свои упражнения, программы и активная сессия с таймером отдыха (в стиле Shagulin)</div>
          </div>
          <div class="chip-group">
            <button class="chip ${sportMode === 'log' ? 'active' : ''}" data-smode="log">Журнал</button>
            <button class="chip ${sportMode === 'session' ? 'active' : ''}" data-smode="session">Тренировка</button>
            <button class="chip ${sportMode === 'programs' ? 'active' : ''}" data-smode="programs">Программы</button>
          </div>
        </div>

        ${sportMode === 'log' ? `
          <div class="bento-grid">
            <div class="glass-card span-8">
              <div class="card-head">
                <span class="card-eyebrow">Записать подход / упражнение</span>
                <button class="btn" id="add-exercise-btn">+ Своё упражнение</button>
              </div>
              <div class="row" style="margin-bottom:12px">
                <select id="sport-ex-select" class="grow">${state.exercises.map((e) => `<option value="${esc(e.name)}">${esc(e.name)}</option>`).join('')}</select>
                <input id="sport-sets" type="number" value="4" style="width:80px" placeholder="Подх."/>
                <input id="sport-reps" type="number" value="12" style="width:80px" placeholder="Повт."/>
                <input id="sport-weight" type="number" step="0.5" value="0" style="width:90px" placeholder="Вес кг"/>
                <button class="btn btn-primary" id="sport-add-btn">Записать</button>
              </div>
              ${state.workouts.slice().reverse().slice(0, 12).map((w) => `
                <div class="list-item">
                  <div class="grow"><strong>${esc(w.exercise)}</strong> · ${w.sets}×${w.reps}${w.weightKg > 0 ? ` (${w.weightKg} кг)` : ''} <span class="muted">· ${w.date}</span></div>
                  <button class="icon-mini" data-del-workout="${w.id}">✕</button>
                </div>`).join('') || '<p class="muted">Тренировок пока нет.</p>'}
            </div>
            <div class="glass-card span-4" style="display:grid;place-items:center">${svgDualBody(mScores)}</div>
          </div>
        ` : sportMode === 'session' ? `
          <div class="glass-card">
            <div class="card-head">
              <div><strong>Активная сессия: ${fmt(sessionSec)}</strong>${restSec > 0 ? ` · <span style="color:var(--warn)">Отдых ${fmt(restSec)}</span>` : ''}</div>
              <div class="row">
                <button class="btn btn-primary" id="toggle-session-timer">${sessionTimer ? 'Пауза' : 'Старт'}</button>
                <button class="btn" data-rest="90">Отдых 90с</button>
                <button class="btn" data-rest="120">Отдых 120с</button>
              </div>
            </div>
            ${activeSession.length === 0 ? '<p class="muted">Откройте «Программы» и нажмите «Начать тренировку».</p>' : activeSession.map((r, i) => `
              <div class="list-item ${r.done ? 'done' : ''}">
                <div class="check-dot" data-sess-done="${i}">${r.done ? '✓' : ''}</div>
                <span class="item-title">${esc(r.name)} (${r.sets}×${r.reps})</span>
              </div>`).join('')}
          </div>
        ` : `
          <div class="bento-grid">
            ${state.programs.map((p) => `
              <div class="glass-card span-6">
                <div class="card-head">
                  <div><strong>${esc(p.name)}</strong><div class="muted">${esc(p.goal)}</div></div>
                  <button class="btn btn-primary" data-start-prog="${p.id}">Начать тренировку</button>
                </div>
                ${p.exercises.map((e) => `<div class="muted" style="margin-bottom:4px">• ${esc(e.name)} — ${e.sets}×${e.reps} (отдых ${e.rest}с)</div>`).join('')}
              </div>`).join('')}
          </div>
        `}
      </div>`;
  }

  // ==================== 6. NUTRITION (FATSECRET + OPEN FOOD FACTS) ====================
  function renderNutrition() {
    const today = todayStr();
    const logs = state.foodLogs.filter((f) => f.date === today);
    const sum = logs.reduce((a, b) => ({ kcal: a.kcal + b.kcal, p: a.p + b.p, f: a.f + b.f, c: a.c + b.c }), { kcal: 0, p: 0, f: 0, c: 0 });

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">Питание и КБЖУ</h1>
              <button class="info-btn" data-info="nutrition">!</button>
            </div>
            <div class="page-sub">Автоподсчёт КБЖУ по весу · поиск по названию и штрихкоду (Open Food Facts)</div>
          </div>
        </div>

        <div class="bento-grid">
          <div class="glass-card contrast span-5">
            <div class="card-eyebrow">Итого за ${today}</div>
            <div class="big-num" style="margin:8px 0">${Math.round(sum.kcal)} ккал</div>
            <div class="muted">Б: ${sum.p.toFixed(1)} г · Ж: ${sum.f.toFixed(1)} г · У: ${sum.c.toFixed(1)} г</div>
            <hr style="border:none;border-top:1px solid rgba(128,128,128,0.25);margin:14px 0"/>
            ${logs.map((l) => `
              <div class="row" style="justify-content:space-between;margin-bottom:6px">
                <span>${esc(l.name)} (${l.grams} г) — ${Math.round(l.kcal)} ккал</span>
                <button class="icon-mini" style="color:inherit" data-del-food="${l.id}">✕</button>
              </div>`).join('') || '<p class="muted">Записей за сегодня нет.</p>'}
          </div>

          <div class="glass-card span-7">
            <div class="row" style="margin-bottom:10px">
              <input id="food-barcode" placeholder="Штрихкод (EAN-13)" style="width:180px"/>
              <button class="btn" id="food-barcode-btn">Найти штрихкод</button>
              <label class="row muted" style="cursor:pointer"><input type="checkbox" id="toggle-off" ${state.onlineFoodEnabled ? 'checked' : ''}/> Онлайн Open Food Facts</label>
            </div>
            <div class="row" style="margin-bottom:12px">
              <input class="grow" id="food-search" placeholder="Поиск продукта (напр. гречка, грудка)..." />
            </div>
            <div id="food-list">${renderFoodList('')}</div>
          </div>
        </div>
      </div>`;
  }

  function renderFoodList(q) {
    const query = q.trim().toLowerCase();
    return state.foodCache
      .filter((f) => !query || f.name.toLowerCase().includes(query))
      .slice(0, 10)
      .map((f) => `
        <div class="list-item" style="cursor:pointer" data-pick-food="${esc(f.barcode)}">
          <div class="grow">
            <strong>${esc(f.name)}</strong>
            <div class="muted">100 г: ${Math.round(f.kcal)} ккал · Б ${f.p} · Ж ${f.f} · У ${f.c}</div>
          </div>
          <span class="btn">+</span>
        </div>`).join('');
  }

  // ==================== 7. BODY METRICS + EXACT DOB + MIFFLIN-ST JEOR ====================
  function renderMetrics() {
    const latest = {};
    for (const m of state.bodyMetrics) latest[m.name] = m;
    const w = latest['Вес']?.value;
    const h = latest['Рост']?.value;
    const calc = w && h ? calcHealth(w, h, state.profile, latest['Талия']?.value, latest['Бёдра']?.value) : null;

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">Параметры тела</h1>
              <button class="info-btn" data-info="metrics">!</button>
            </div>
            <div class="page-sub">ИМТ (ВОЗ), точный возраст по дате рождения и КБЖУ по Mifflin–St Jeor (1990) и ISSN (2017)</div>
          </div>
        </div>

        <div class="glass-card" style="margin-bottom:16px;border-color:rgba(251,191,36,0.45)">
          <span style="color:var(--warn);font-weight:700">Важно:</span>
          <span class="muted">все расчёты носят рекомендательный информационный характер и не являются заключением врача.</span>
        </div>

        <div class="bento-grid">
          <div class="glass-card span-6">
            <div class="card-eyebrow" style="margin-bottom:10px">Новый замер</div>
            <div class="row" style="margin-bottom:14px">
              <select id="bm-name">
                <option>Вес</option><option>Рост</option><option>Талия</option><option>Грудь</option><option>Бёдра</option><option>Бицепс</option>
              </select>
              <input id="bm-val" type="number" step="0.1" placeholder="Значение" style="width:120px"/>
              <button class="btn btn-primary" id="bm-add">Сохранить</button>
            </div>
            <div class="card-eyebrow" style="margin-bottom:8px">Профиль для расчёта</div>
            <div class="row" style="margin-bottom:10px">
              <label class="muted">Дата рождения: <input type="date" id="prof-dob" value="${esc(state.profile.dob)}"/></label>
              <span class="muted">Возраст: <strong>${calcExactAge(state.profile.dob)} л.</strong></span>
            </div>
            <div class="chip-group">
              ${[['none', 'Без цели'], ['cut', 'Сушка (−18%)'], ['maintain', 'Поддержание'], ['bulk', 'Набор (+12%)']].map(([k, l]) => `<button class="chip ${state.profile.goal === k ? 'active' : ''}" data-goal="${k}">${l}</button>`).join('')}
            </div>
          </div>

          <div class="glass-card contrast span-6">
            <div class="card-eyebrow">Рекомендация КБЖУ и ИМТ</div>
            ${calc ? `
              <div class="big-num" style="margin:8px 0">${calc.kcal} ккал / день</div>
              <div class="muted" style="margin-bottom:10px">ИМТ: ${calc.bmi.toFixed(1)} (${calc.bmiCat}) · BMR ${calc.bmr} · TDEE ${calc.tdee}</div>
              <div class="row" style="gap:12px;margin-bottom:10px">
                <span><strong>Белки:</strong> ${calc.p} г</span>
                <span><strong>Жиры:</strong> ${calc.f} г</span>
                <span><strong>Углеводы:</strong> ${calc.c} г</span>
              </div>
              <p class="muted" style="line-height:1.45">${esc(calc.advice)}</p>
            ` : '<p class="muted" style="margin-top:10px">Добавьте замеры «Вес» (кг) и «Рост» (см), чтобы увидеть расчёт.</p>'}
          </div>
        </div>
      </div>`;
  }

  // ==================== 8. SUMMARY (AUTO LIFE WHEEL + GOALS) ====================
  function renderSummary() {
    const today = todayStr();
    const sleepCnt = Object.keys(state.sleepLogs).length;
    const habitCnt = Object.values(state.habitLogs).reduce((a, b) => a + b.length, 0);
    const axes = [
      ['Сон', Math.min(10, Math.max(1, sleepCnt))],
      ['Привычки', Math.min(10, Math.max(1, Math.round(habitCnt / 2)))],
      ['Вода', Math.min(10, Math.max(1, Math.round(((state.waterLogs[today] || 0) / state.profile.waterGoalMl) * 10)))],
      ['Спорт', Math.min(10, Math.max(1, state.workouts.length))],
      ['Питание', Math.min(10, Math.max(1, state.foodLogs.length))],
      ['Задачи', Math.min(10, Math.max(1, state.tasks.filter((t) => t.done).length * 2))],
    ];

    return `
      <div class="container">
        <div class="page-head">
          <div>
            <div class="page-title-row">
              <h1 class="page-title">Итоги и Цели</h1>
              <button class="info-btn" data-info="summary">!</button>
            </div>
            <div class="page-sub">Автоматическое Колесо баланса из реальных данных и редактируемая Карта фокуса</div>
          </div>
        </div>

        <div class="bento-grid">
          <div class="glass-card span-6">
            <div class="card-eyebrow" style="margin-bottom:12px">Колесо баланса (авто)</div>
            ${axes.map(([name, val]) => `
              <div class="meter-row">
                <div class="meter-label"><span>${name}</span><span>${val} / 10</span></div>
                <div class="meter-track"><div class="meter-fill" style="width:${val * 10}%"></div></div>
              </div>`).join('')}
          </div>

          <div class="glass-card span-6">
            <div class="card-head">
              <span class="card-eyebrow">Карта фокуса (${selYear})</span>
              <button class="btn" id="add-goal-btn">+ Цель</button>
            </div>
            ${state.focusGoals.map((g) => `
              <div class="list-item ${g.done ? 'done' : ''}">
                <div class="check-dot" data-toggle-goal="${g.id}">${g.done ? '✓' : ''}</div>
                <div class="grow">
                  <div class="item-title">${esc(g.title)}</div>
                  <div class="muted">${esc(g.branch)}</div>
                </div>
                <button class="icon-mini" data-del-goal="${g.id}">✕</button>
              </div>`).join('')}
          </div>
        </div>
      </div>`;
  }

  // ==================== 9. SETTINGS ====================
  function renderSettings() {
    return `
      <div class="container">
        <div class="page-head">
          <div><h1 class="page-title">Настройки</h1><div class="page-sub">Профиль, тема, бэкапы JSON и масштаб (Ctrl +/-/0)</div></div>
        </div>
        <div class="bento-grid">
          <div class="glass-card span-6 col">
            <div class="card-eyebrow">Профиль и цели</div>
            <input id="set-name" placeholder="Ваше имя" value="${esc(state.profile.name)}"/>
            <input id="set-water" type="number" placeholder="Цель воды (мл)" value="${state.profile.waterGoalMl}"/>
            <input id="set-steps" type="number" placeholder="Цель шагов" value="${state.profile.stepsGoal}"/>
            <button class="btn btn-primary" id="save-settings-btn">Сохранить профиль</button>
          </div>
          <div class="glass-card span-6 col">
            <div class="card-eyebrow">Данные и бэкапы</div>
            <div class="row">
              <button class="btn" id="export-json-btn">Скачать бэкап (JSON)</button>
              <button class="btn" id="import-json-btn">Восстановить (JSON)</button>
              <button class="btn btn-danger" id="clear-data-btn">Сбросить всё</button>
            </div>
            <input type="file" id="import-file" accept=".json" style="display:none"/>
            <p class="muted">Лицензия MIT · Данные хранятся локально на устройстве без телеметрии.</p>
          </div>
        </div>
      </div>`;
  }

  // ==================== EVENT BINDING ====================
  function bindCurrentTabEvents() {
    document.querySelectorAll('[data-info]').forEach((b) => {
      b.onclick = () => showInfo('Справка PulseTrack', 'Все данные сохраняются локально и мгновенно обновляют дашборд.', ['Переключайтесь между разделами в нижней панели.', 'Используйте Ctrl + / - для масштаба.']);
    });

    document.querySelectorAll('[data-water]').forEach((b) => {
      b.onclick = () => {
        const today = todayStr();
        state.waterLogs[today] = Math.max(0, Math.min(15000, (state.waterLogs[today] || 0) + Number(b.dataset.water)));
        persist();
        render();
      };
    });

    document.querySelectorAll('[data-steps]').forEach((b) => {
      b.onclick = () => {
        const today = todayStr();
        state.stepsLogs[today] = Math.max(0, Math.min(100000, (state.stepsLogs[today] || 0) + Number(b.dataset.steps)));
        persist();
        render();
      };
    });

    const sleepSlider = $('sleep-dial-slider');
    if (sleepSlider) {
      sleepSlider.oninput = () => { $('sleep-dial-val').textContent = `${Number(sleepSlider.value).toFixed(1)} ч`; };
      sleepSlider.onchange = () => {
        const h = Number(sleepSlider.value);
        state.sleepLogs[todayStr()] = { hours: h, level: hoursToSleepLevel(h) };
        persist();
        render();
      };
    }

    document.querySelectorAll('[data-toggle-habit]').forEach((el) => {
      el.onclick = () => {
        const id = Number(el.dataset.toggleHabit);
        const today = todayStr();
        const arr = state.habitLogs[today] || [];
        const idx = arr.indexOf(id);
        if (idx >= 0) arr.splice(idx, 1); else arr.push(id);
        state.habitLogs[today] = arr;
        persist();
        render();
      };
    });

    const qtBtn = $('quick-task-add');
    if (qtBtn) {
      qtBtn.onclick = () => {
        const val = $('quick-task-input').value.trim();
        if (!val) return;
        state.tasks.push({ id: Date.now(), date: todayStr(), title: val, done: false, startTime: '', priority: 2 });
        persist();
        render();
      };
    }

    document.querySelectorAll('[data-toggle-task]').forEach((el) => {
      el.onclick = (e) => {
        e.stopPropagation();
        const id = Number(el.dataset.toggleTask);
        const t = state.tasks.find((x) => x.id === id);
        if (t) { t.done = !t.done; persist(); render(); }
      };
    });

    if ($('goto-habits')) $('goto-habits').onclick = () => setTab('habits');
    if ($('goto-sport')) $('goto-sport').onclick = () => setTab('sport');
    if ($('open-ai-coach')) {
      $('open-ai-coach').onclick = () => showInfo('Локальный ИИ-коуч', 'Анализирует ваш сон, воду, тренировки и привычки полностью офлайн.', [
        `Записано тренировок: ${state.workouts.length}`,
        `Отмечено дней сна: ${Object.keys(state.sleepLogs).length}`,
      ]);
    }

    // Calendar events
    document.querySelectorAll('[data-cal-day]').forEach((c) => {
      c.onclick = () => { selectedDate = c.dataset.calDay; render(); };
    });
    if ($('cal-quick-btn')) {
      $('cal-quick-btn').onclick = () => {
        const v = $('cal-quick-input').value.trim();
        if (!v) return;
        state.tasks.push({ id: Date.now(), date: selectedDate, title: v, done: false, startTime: '', priority: 2 });
        persist();
        render();
      };
    }
    if ($('cal-add-event-btn')) {
      $('cal-add-event-btn').onclick = () => {
        showModal(`
          <h3>Новое событие (${selectedDate})</h3>
          <div class="col" style="margin-top:12px">
            <input id="ev-title" placeholder="Название события"/>
            <input id="ev-time" placeholder="Время начала (напр. 14:00)"/>
            <select id="ev-prio"><option value="2">Средний приоритет</option><option value="3">Высокий</option><option value="4">Срочный</option></select>
            <div class="row" style="justify-content:flex-end">
              <button class="btn" id="ev-cancel">Отмена</button>
              <button class="btn btn-primary" id="ev-save">Создать</button>
            </div>
          </div>`);
        $('ev-cancel').onclick = closeModal;
        $('ev-save').onclick = () => {
          const title = $('ev-title').value.trim();
          if (!title) return;
          state.tasks.push({ id: Date.now(), date: selectedDate, title, startTime: $('ev-time').value.trim(), priority: Number($('ev-prio').value), done: false });
          persist();
          closeModal();
          render();
        };
      };
    }
    document.querySelectorAll('[data-del-task]').forEach((b) => {
      b.onclick = () => { state.tasks = state.tasks.filter((t) => t.id !== Number(b.dataset.delTask)); persist(); render(); };
    });

    // Habits events
    document.querySelectorAll('[data-hview]').forEach((b) => { b.onclick = () => { habitsView = b.dataset.hview; render(); }; });
    if ($('add-habit-btn')) {
      $('add-habit-btn').onclick = () => {
        const name = $('new-habit-name').value.trim();
        if (!name) return;
        state.habits.push({ id: Date.now(), name, category: $('new-habit-cat').value });
        persist();
        render();
      };
    }
    if ($('add-cat-btn')) {
      $('add-cat-btn').onclick = () => {
        const cat = prompt('Название новой категории:');
        if (cat && cat.trim()) { state.habitCategories.push(cat.trim()); persist(); render(); }
      };
    }
    document.querySelectorAll('[data-del-habit]').forEach((b) => {
      b.onclick = () => { state.habits = state.habits.filter((h) => h.id !== Number(b.dataset.delHabit)); persist(); render(); };
    });
    document.querySelectorAll('[data-habit-cell]').forEach((el) => {
      el.onclick = () => {
        const [hidStr, day] = el.dataset.habitCell.split('|');
        const hid = Number(hidStr);
        const arr = state.habitLogs[day] || [];
        const i = arr.indexOf(hid);
        if (i >= 0) arr.splice(i, 1); else arr.push(hid);
        state.habitLogs[day] = arr;
        persist();
        render();
      };
    });

    // Sleep 365
    document.querySelectorAll('[data-sleep-cell]').forEach((el) => {
      el.onclick = () => {
        const day = el.dataset.sleepCell;
        showModal(`
          <h3>Сон за ${day}</h3>
          <div class="col" style="margin-top:12px">
            ${Object.entries(SLEEP_COLORS).map(([k, v]) => `<button class="btn" data-pick-sleep="${k}"><span style="color:${v.color}">●</span> ${v.label}</button>`).join('')}
            <button class="btn btn-danger" data-pick-sleep="clear">Очистить</button>
          </div>`);
        document.querySelectorAll('[data-pick-sleep]').forEach((btn) => {
          btn.onclick = () => {
            const lvl = btn.dataset.pickSleep;
            if (lvl === 'clear') delete state.sleepLogs[day];
            else state.sleepLogs[day] = { level: lvl, hours: lvl === 'green' ? 8.3 : lvl === 'lime' ? 7.5 : lvl === 'yellow' ? 6.5 : 5.2 };
            persist();
            closeModal();
            render();
          };
        });
      };
    });

    // Sport
    document.querySelectorAll('[data-smode]').forEach((b) => { b.onclick = () => { sportMode = b.dataset.smode; render(); }; });
    if ($('sport-add-btn')) {
      $('sport-add-btn').onclick = () => {
        state.workouts.push({
          id: Date.now(),
          date: todayStr(),
          exercise: $('sport-ex-select').value,
          sets: Number($('sport-sets').value) || 3,
          reps: Number($('sport-reps').value) || 10,
          weightKg: Number($('sport-weight').value) || 0,
        });
        persist();
        render();
      };
    }
    if ($('add-exercise-btn')) {
      $('add-exercise-btn').onclick = () => {
        const name = prompt('Название нового упражнения:');
        if (name && name.trim()) { state.exercises.push({ name: name.trim(), group: 'Грудь', sets: 3, reps: 12 }); persist(); render(); }
      };
    }
    document.querySelectorAll('[data-del-workout]').forEach((b) => {
      b.onclick = () => { state.workouts = state.workouts.filter((w) => w.id !== Number(b.dataset.delWorkout)); persist(); render(); };
    });
    document.querySelectorAll('[data-start-prog]').forEach((b) => {
      b.onclick = () => {
        const p = state.programs.find((x) => x.id === Number(b.dataset.startProg));
        if (!p) return;
        activeSession = p.exercises.map((e) => ({ ...e, done: false }));
        sportMode = 'session';
        render();
      };
    });
    document.querySelectorAll('[data-sess-done]').forEach((b) => {
      b.onclick = () => {
        const idx = Number(b.dataset.sessDone);
        activeSession[idx].done = !activeSession[idx].done;
        if (activeSession[idx].done) {
          state.workouts.push({ id: Date.now(), date: todayStr(), exercise: activeSession[idx].name, sets: activeSession[idx].sets, reps: activeSession[idx].reps, weightKg: 0 });
          persist();
        }
        render();
      };
    });
    if ($('toggle-session-timer')) {
      $('toggle-session-timer').onclick = () => {
        if (sessionTimer) { clearInterval(sessionTimer); sessionTimer = null; }
        else sessionTimer = setInterval(() => { sessionSec++; if (sportMode === 'session') render(); }, 1000);
        render();
      };
    }
    document.querySelectorAll('[data-rest]').forEach((b) => {
      b.onclick = () => {
        clearInterval(restTimer);
        restSec = Number(b.dataset.rest);
        restTimer = setInterval(() => {
          restSec--;
          if (restSec <= 0) { clearInterval(restTimer); restSec = 0; toast('Отдых завершён!'); }
          if (sportMode === 'session') render();
        }, 1000);
        render();
      };
    });

    // Nutrition
    if ($('food-search')) {
      $('food-search').oninput = (e) => { $('food-list').innerHTML = renderFoodList(e.target.value); bindFoodPick(); };
    }
    if ($('toggle-off')) {
      $('toggle-off').onchange = (e) => { state.onlineFoodEnabled = e.target.checked; persist(); };
    }
    if ($('food-barcode-btn')) {
      $('food-barcode-btn').onclick = async () => {
        const code = $('food-barcode').value.trim();
        if (!code) return;
        let found = state.foodCache.find((f) => f.barcode === code);
        if (!found && state.onlineFoodEnabled) {
          try {
            const res = await fetch(`https://world.openfoodfacts.org/api/v2/product/${encodeURIComponent(code)}.json`);
            const j = await res.json();
            if (j.status === 1 && j.product) {
              const n = j.product.nutriments || {};
              found = { barcode: code, name: j.product.product_name_ru || j.product.product_name || code, kcal: Number(n['energy-kcal_100g'] || 0), p: Number(n.proteins_100g || 0), f: Number(n.fat_100g || 0), c: Number(n.carbohydrates_100g || 0) };
              state.foodCache.unshift(found);
              persist();
            }
          } catch (_) { toast('Ошибка запроса к Open Food Facts'); }
        }
        if (found) openFoodGrams(found); else toast('Товар не найден (включите Open Food Facts для поиска онлайн).');
      };
    }
    bindFoodPick();
    document.querySelectorAll('[data-del-food]').forEach((b) => {
      b.onclick = () => { state.foodLogs = state.foodLogs.filter((f) => f.id !== Number(b.dataset.delFood)); persist(); render(); };
    });

    // Body Metrics
    if ($('bm-add')) {
      $('bm-add').onclick = () => {
        const val = Number($('bm-val').value);
        if (!val) return;
        const name = $('bm-name').value;
        state.bodyMetrics.push({ id: Date.now(), date: todayStr(), name, value: val, unit: name === 'Вес' ? 'кг' : 'см' });
        persist();
        render();
      };
    }
    if ($('prof-dob')) {
      $('prof-dob').onchange = (e) => { state.profile.dob = e.target.value; persist(); render(); };
    }
    document.querySelectorAll('[data-goal]').forEach((b) => {
      b.onclick = () => { state.profile.goal = b.dataset.goal; persist(); render(); };
    });

    // Summary Goals
    if ($('add-goal-btn')) {
      $('add-goal-btn').onclick = () => {
        const title = prompt('Новая цель на год:');
        if (title && title.trim()) {
          state.focusGoals.push({ id: Date.now(), year: selYear, branch: 'Личное', title: title.trim(), done: false });
          persist();
          render();
        }
      };
    }
    document.querySelectorAll('[data-toggle-goal]').forEach((b) => {
      b.onclick = () => {
        const g = state.focusGoals.find((x) => x.id === Number(b.dataset.toggleGoal));
        if (g) { g.done = !g.done; persist(); render(); }
      };
    });
    document.querySelectorAll('[data-del-goal]').forEach((b) => {
      b.onclick = () => { state.focusGoals = state.focusGoals.filter((g) => g.id !== Number(b.dataset.delGoal)); persist(); render(); };
    });

    // Settings
    if ($('save-settings-btn')) {
      $('save-settings-btn').onclick = () => {
        state.profile.name = $('set-name').value.trim();
        state.profile.waterGoalMl = Math.max(500, Number($('set-water').value) || 2500);
        state.profile.stepsGoal = Math.max(1000, Number($('set-steps').value) || 10000);
        persist();
        toast('Профиль сохранён!');
      };
    }
    if ($('export-json-btn')) {
      $('export-json-btn').onclick = () => {
        const blob = new Blob([JSON.stringify(state, null, 2)], { type: 'application/json' });
        const a = document.createElement('a');
        a.href = URL.createObjectURL(blob);
        a.download = `pulsetrack-tauri-backup-${todayStr()}.json`;
        a.click();
      };
    }
    if ($('import-json-btn')) $('import-json-btn').onclick = () => $('import-file').click();
    if ($('import-file')) {
      $('import-file').onchange = async (e) => {
        const file = e.target.files[0];
        if (!file) return;
        state = JSON.parse(await file.text());
        persist();
        applyThemeAndScale();
        render();
        toast('Бэкап восстановлен!');
      };
    }
    if ($('clear-data-btn')) {
      $('clear-data-btn').onclick = () => {
        if (confirm('Удалить все данные приложения?')) { state = defaultState(); persist(); render(); }
      };
    }
  }

  function bindFoodPick() {
    document.querySelectorAll('[data-pick-food]').forEach((el) => {
      el.onclick = () => {
        const prod = state.foodCache.find((f) => f.barcode === el.dataset.pickFood);
        if (prod) openFoodGrams(prod);
      };
    });
  }

  function openFoodGrams(prod) {
    showModal(`
      <h3>${esc(prod.name)}</h3>
      <p class="muted" style="margin:6px 0 12px">На 100 г: ${Math.round(prod.kcal)} ккал</p>
      <div class="col">
        <input id="fg-grams" type="number" value="100" placeholder="Вес (г)"/>
        <div class="row" style="justify-content:flex-end">
          <button class="btn" id="fg-cancel">Отмена</button>
          <button class="btn btn-primary" id="fg-add">Добавить</button>
        </div>
      </div>`);
    $('fg-cancel').onclick = closeModal;
    $('fg-add').onclick = () => {
      const g = Math.max(1, Number($('fg-grams').value) || 100);
      state.foodLogs.push({ id: Date.now(), date: todayStr(), name: prod.name, grams: g, kcal: prod.kcal * g / 100, p: prod.p * g / 100, f: prod.f * g / 100, c: prod.c * g / 100 });
      persist();
      closeModal();
      render();
    };
  }

  async function init() {
    state = await loadState();
    applyThemeAndScale();

    setInterval(() => {
      const d = new Date();
      $('live-clock').textContent = d.toTimeString().slice(0, 8);
    }, 1000);

    document.querySelectorAll('.dock-btn').forEach((b) => { b.onclick = () => setTab(b.dataset.tab); });
    $('brand-home').onclick = () => setTab('today');
    $('btn-settings').onclick = () => setTab('settings');
    $('btn-theme').onclick = () => { state.theme = state.theme === 'dark' ? 'light' : 'dark'; applyThemeAndScale(); persist(); };
    $('btn-orient').onclick = () => { state.verticalDesktop = !state.verticalDesktop; setWindowOrientation(state.verticalDesktop); persist(); };
    $('prev-month').onclick = () => { if (selMonth === 1) { selMonth = 12; selYear--; } else selMonth--; render(); };
    $('next-month').onclick = () => { if (selMonth === 12) { selMonth = 1; selYear++; } else selMonth++; render(); };
    $('btn-quick-add').onclick = () => {
      state.waterLogs[todayStr()] = (state.waterLogs[todayStr()] || 0) + 250;
      persist();
      toast('+250 мл воды добавлено');
      render();
    };

    window.addEventListener('keydown', (e) => {
      if (!e.ctrlKey) return;
      if (e.key === '=' || e.key === '+') { e.preventDefault(); state.uiScale = Math.min(1.4, +(state.uiScale + 0.05).toFixed(2)); applyThemeAndScale(); persist(); }
      if (e.key === '-') { e.preventDefault(); state.uiScale = Math.max(0.75, +(state.uiScale - 0.05).toFixed(2)); applyThemeAndScale(); persist(); }
      if (e.key === '0') { e.preventDefault(); state.uiScale = 1; applyThemeAndScale(); persist(); }
    });

    window.addEventListener('resize', updateDockPill);
    $('modal-backdrop').onclick = (e) => { if (e.target === $('modal-backdrop')) closeModal(); };

    render();
    setTimeout(updateDockPill, 50);
  }

  init();
})();
