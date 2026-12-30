// 作業計入規則：教師端畫面與家長查詢端發布共用，日期一律用 'YYYY-MM-DD' 字串。
// 作業流程是「今天指派、回家寫、下一個上課日交」，所以：
// - 明天交：還沒到下一個上課日的作業，不算欠交、不算目標、不算完成率（提前交了仍算當日完成數）。
// - 已結清：指派超過 SETTLE_DAYS 天仍未完成（未交或待訂）的作業，不再算欠交與完成率；原本的狀態照樣保留，老師可釘選不結清。
// - 完成率：只看最近 RATE_SCHOOL_DAYS 個上課日指派、已經該交的作業。
// 上課日為週一至週五，扣掉老師標記的放假日。
(function (root) {
    const SETTLE_DAYS = 14;
    const RATE_SCHOOL_DAYS = 10;
    const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

    // 用 UTC 計算，避免時區與日光節約影響「第幾天、星期幾」
    const toUTC = (d) => { const [y, m, day] = d.split('-').map(Number); return Date.UTC(y, m - 1, day); };
    const fromUTC = (ms) => new Date(ms).toISOString().slice(0, 10);
    const addDays = (d, n) => fromUTC(toUTC(d) + n * 86400000);
    const daysBetween = (a, b) => Math.round((toUTC(b) - toUTC(a)) / 86400000);
    const weekday = (d) => new Date(toUTC(d)).getUTCDay();

    function isSchoolDay(d, holidays) { const w = weekday(d); return w >= 1 && w <= 5 && !(holidays && holidays[d]); }
    // 某天之後（不含當天）的第一個上課日；放假日設得太多時，最多往後找一年
    function nextSchoolDay(d, holidays) { let x = d; for (let i = 0; i < 366; i++) { x = addDays(x, 1); if (isSchoolDay(x, holidays)) return x; } return addDays(d, 1); }
    // 最近 n 個上課日（含今天，若今天上課）中最早的一天
    function recentSchoolDaysStart(today, holidays, n) { let x = today, found = 0, start = today; for (let i = 0; i < 400 && found < n; i++) { if (isSchoolDay(x, holidays)) { found++; start = x; } x = addDays(x, -1); } return start; }
    // 今天之前（不含今天）的最近 n 個上課日，由舊到新
    function previousSchoolDays(today, holidays, n) { const out = []; let x = today; for (let i = 0; i < 400 && out.length < n; i++) { x = addDays(x, -1); if (isSchoolDay(x, holidays)) out.unshift(x); } return out; }

    // ctx = { today, holidays: { 日期: true }, pins: { 作業: true } }
    function makeContext(today, holidays, pins) { return { today, holidays: holidays || {}, pins: pins || {} }; }
    const dateOf = (taskDates, t) => { const d = taskDates && taskDates[t]; return typeof d === 'string' && DATE_RE.test(d) ? d : null; };
    // 該交了嗎：沒有指派日期的舊作業一律算該交
    function isDue(taskDates, t, ctx) { const d = dateOf(taskDates, t); return !d || ctx.today >= nextSchoolDay(d, ctx.holidays); }
    function dueDate(taskDates, t, ctx) { const d = dateOf(taskDates, t); return d ? nextSchoolDay(d, ctx.holidays) : null; }
    const isTurnedIn = (s) => s === 2 || s === 3;
    function isSettled(taskDates, t, status, ctx) {
        const d = dateOf(taskDates, t);
        return !!d && !isTurnedIn(status) && !ctx.pins[t] && daysBetween(d, ctx.today) > SETTLE_DAYS;
    }
    // 一格作業的計入狀態：'pending' 明天交（還沒到期）、'settled' 已結清、'owed' 欠交、'done' 已交（含批改中）
    function classify(taskDates, t, status, ctx) {
        if (isTurnedIn(status)) return 'done';
        if (!isDue(taskDates, t, ctx)) return 'pending';
        if (isSettled(taskDates, t, status, ctx)) return 'settled';
        return 'owed';
    }
    // 算進完成率的作業：最近 RATE_SCHOOL_DAYS 個上課日指派、已該交、未結清（沒有日期的舊作業不算）
    function inRateWindow(taskDates, t, status, ctx) {
        const d = dateOf(taskDates, t);
        if (!d || d < recentSchoolDaysStart(ctx.today, ctx.holidays, RATE_SCHOOL_DAYS)) return false;
        const c = classify(taskDates, t, status, ctx);
        return c === 'done' || c === 'owed';
    }

    // 家長端狀態代碼：0–3 與教師端相同；4 明天交、5 已結清（原未交）、6 已結清（原待訂）
    function publicStatus(taskDates, t, status, ctx) {
        const c = classify(taskDates, t, status, ctx);
        if (c === 'pending' && !status) return 4;
        if (c === 'settled') return status === 1 ? 6 : 5;
        return status || 0;
    }

    root.TaskRules = { SETTLE_DAYS, RATE_SCHOOL_DAYS, addDays, daysBetween, weekday, isSchoolDay, nextSchoolDay, recentSchoolDaysStart, previousSchoolDays, makeContext, isDue, dueDate, isTurnedIn, isSettled, classify, inRateWindow, publicStatus };
})(globalThis);
