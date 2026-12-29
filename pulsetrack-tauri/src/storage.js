// Local-first storage bridge: uses Tauri Rust app_data_dir when inside Tauri,
// and falls back seamlessly to localStorage when previewed in any browser.
(function () {
  const LS_KEY = 'pulsetrack_tauri_v1_state';
  const todayStr = () => new Date().toISOString().slice(0, 10);

  const defaultState = () => ({
    version: 1,
    theme: 'dark',
    uiScale: 1.0,
    verticalDesktop: false,
    onboardingDone: false,
    profile: {
      name: '',
      sex: 'male',
      dob: '',
      activity: 1.55,
      goal: 'none', // 'none' | 'cut' | 'maintain' | 'bulk'
      waterGoalMl: 2500,
      stepsGoal: 10000,
    },
    habits: [
      { id: 1, name: 'Выпить норму воды', category: 'Вода' },
      { id: 2, name: 'Физическая активность', category: 'Спорт' },
      { id: 3, name: 'Лечь спать вовремя', category: 'Режим' },
    ],
    habitCategories: ['Здоровье', 'Вода', 'Спорт', 'Питание', 'Режим', 'Рост'],
    habitLogs: {}, // { 'YYYY-MM-DD': [habitId, ...] }
    sleepLogs: {}, // { 'YYYY-MM-DD': { level: 'green'|'lime'|'yellow'|'red', hours: 8.0 } }
    waterLogs: {}, // { 'YYYY-MM-DD': ml }
    stepsLogs: {}, // { 'YYYY-MM-DD': steps }
    tasks: [], // { id, date, title, done, startTime, endTime, type, priority, recurrence, label }
    exercises: [
      { name: 'Отжимания', group: 'Грудь', sets: 4, reps: 20 },
      { name: 'Подтягивания', group: 'Спина / Руки', sets: 4, reps: 10 },
      { name: 'Жим лёжа', group: 'Грудь', sets: 4, reps: 8 },
      { name: 'Приседания', group: 'Ноги', sets: 4, reps: 10 },
      { name: 'Становая тяга', group: 'Спина / Руки', sets: 3, reps: 6 },
      { name: 'Брусья', group: 'Грудь', sets: 3, reps: 12 },
      { name: 'Пресс', group: 'Кор', sets: 3, reps: 20 },
      { name: 'Бег (км)', group: 'Ноги', sets: 1, reps: 5 },
    ],
    programs: [
      {
        id: 1,
        name: 'Full Body 3×/нед',
        goal: 'Сила и форма',
        exercises: [
          { name: 'Приседания', sets: 4, reps: 10, rest: 120 },
          { name: 'Жим лёжа', sets: 4, reps: 8, rest: 120 },
          { name: 'Подтягивания', sets: 3, reps: 10, rest: 90 },
          { name: 'Пресс', sets: 3, reps: 20, rest: 60 },
        ],
      },
    ],
    workouts: [], // { id, date, exercise, sets, reps, weightKg }
    foodCache: [
      { barcode: 'local_chicken', name: 'Куриная грудка (отварная)', kcal: 137, p: 29.8, f: 1.8, c: 0 },
      { barcode: 'local_egg', name: 'Яйцо куриное', kcal: 157, p: 12.7, f: 11.5, c: 0.7 },
      { barcode: 'local_tvorog', name: 'Творог 5%', kcal: 121, p: 16, f: 5, c: 3 },
      { barcode: 'local_oats', name: 'Овсяные хлопья', kcal: 352, p: 12.3, f: 6.2, c: 61.8 },
      { barcode: 'local_buckwheat', name: 'Гречка (сухая)', kcal: 313, p: 12.6, f: 3.3, c: 62.1 },
      { barcode: 'local_rice', name: 'Рис отварной', kcal: 130, p: 2.7, f: 0.3, c: 28.2 },
      { barcode: 'local_banana', name: 'Банан', kcal: 96, p: 1.5, f: 0.2, c: 21.8 },
      { barcode: 'local_whey', name: 'Сывороточный протеин', kcal: 390, p: 78, f: 5, c: 7 },
    ],
    foodLogs: [], // { id, date, meal, name, grams, kcal, p, f, c }
    onlineFoodEnabled: false,
    bodyMetrics: [], // { id, date, name, value, unit }
    focusGoals: [
      { id: 1, year: new Date().getFullYear(), branch: 'Здоровье и спорт', title: 'Регулярные тренировки 3–4×/нед', done: false },
      { id: 2, year: new Date().getFullYear(), branch: 'Режим и сон', title: 'Сон 7.5–8.5 часов стабильно', done: false },
      { id: 3, year: new Date().getFullYear(), branch: 'Обучение и рост', title: 'Ежедневная практика навыка', done: false },
    ],
    notifications: { enabled: false, intervalHours: 3, startHour: 9, endHour: 22 },
  });

  async function loadState() {
    let raw = '';
    if (window.__TAURI__?.core?.invoke) {
      try {
        raw = await window.__TAURI__.core.invoke('load_app_data');
      } catch (_) {}
    }
    if (!raw) raw = localStorage.getItem(LS_KEY) || '';
    const base = defaultState();
    if (!raw) return base;
    try {
      const parsed = JSON.parse(raw);
      return {
        ...base,
        ...parsed,
        profile: { ...base.profile, ...(parsed.profile || {}) },
        notifications: { ...base.notifications, ...(parsed.notifications || {}) },
      };
    } catch (_) {
      return base;
    }
  }

  async function saveState(state) {
    const json = JSON.stringify(state);
    localStorage.setItem(LS_KEY, json);
    if (window.__TAURI__?.core?.invoke) {
      try {
        await window.__TAURI__.core.invoke('save_app_data', { json });
      } catch (_) {}
    }
  }

  async function setWindowOrientation(vertical) {
    if (window.__TAURI__?.core?.invoke) {
      try {
        await window.__TAURI__.core.invoke('set_window_orientation', { vertical });
      } catch (_) {}
    }
  }

  function calcExactAge(dobIso) {
    if (!dobIso) return 20;
    const dob = new Date(dobIso);
    if (Number.isNaN(dob.getTime())) return 20;
    const now = new Date();
    let age = now.getFullYear() - dob.getFullYear();
    const m = now.getMonth() - dob.getMonth();
    if (m < 0 || (m === 0 && now.getDate() < dob.getDate())) age--;
    return Math.max(12, Math.min(110, age));
  }

  // Evidence-based: Mifflin-St Jeor (1990), WHO BMI, ISSN Protein (2017)
  function calcHealth(weightKg, heightCm, profile, waistCm, hipsCm) {
    const hM = heightCm / 100;
    const bmi = weightKg / (hM * hM);
    const bmiCat = bmi < 18.5 ? 'Недостаточная масса (ВОЗ)' : bmi < 25 ? 'Нормальный диапазон (ВОЗ)' : bmi < 30 ? 'Избыточная масса (ВОЗ)' : 'Ожирение (ВОЗ)';
    const age = calcExactAge(profile.dob);
    const base = 10 * weightKg + 6.25 * heightCm - 5 * age;
    const bmr = profile.sex === 'female' ? base - 161 : base + 5;
    const tdee = bmr * (profile.activity || 1.55);

    let calFactor = 1.0, pKg = 1.6, fKg = 0.9, advice = 'Норма поддержки веса (TDEE).';
    if (profile.goal === 'bulk') {
      calFactor = 1.12; pKg = 1.8; fKg = 0.85;
      advice = 'Профицит +12% для чистого набора. Белок 1.8 г/кг (ISSN 2017), жиры ~0.85 г/кг, остальное — углеводы.';
    } else if (profile.goal === 'cut') {
      calFactor = 0.82; pKg = 2.0; fKg = 0.8;
      advice = 'Дефицит −18% для снижения жира. Белок 2.0 г/кг защищает мышцы (ISSN 2017).';
    }

    const kcal = Math.round(tdee * calFactor);
    const p = Math.round(weightKg * pKg);
    const f = Math.round(weightKg * fKg);
    const c = Math.max(50, Math.round((kcal - (p * 4 + f * 9)) / 4));
    return {
      bmi, bmiCat, age, bmr: Math.round(bmr), tdee: Math.round(tdee),
      kcal, p, f, c,
      wth: waistCm && heightCm ? (waistCm / heightCm).toFixed(2) : null,
      wthip: waistCm && hipsCm ? (waistCm / hipsCm).toFixed(2) : null,
      advice,
    };
  }

  window.PTStore = {
    todayStr,
    loadState,
    saveState,
    setWindowOrientation,
    calcExactAge,
    calcHealth,
    defaultState,
  };
})();
