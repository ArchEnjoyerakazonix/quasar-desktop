.pragma library

function dayKey(ms) {
    var d = new Date(ms);
    return d.getFullYear() + "-" + (d.getMonth() + 1) + "-" + d.getDate();
}
function weekKey(ms) {
    var d = new Date(ms);
    d.setHours(12, 0, 0, 0);
    d.setDate(d.getDate() - ((d.getDay() + 6) % 7));
    return dayKey(d.getTime());
}
function load(old, now) {
    var data = old && old.version === 2 ? old : {
        version: 2, day: dayKey(now), week: weekKey(now),
        weekTotalMinutes: 0, todayMinutes: 0, categories: {}, todayCategories: {},
        apps: old && Array.isArray(old.apps) ? old.apps.map(function(a) {
            var copy = Object.assign({}, a); copy.weekMinutes = 0; copy.todayMinutes = 0; return copy;
        }) : [],
        legacyStats: old || null
    };
    data.apps = Array.isArray(data.apps) ? data.apps : [];
    data.categories = data.categories || {};
    data.todayCategories = data.todayCategories || {};
    rollover(data, now);
    return data;
}
function rollover(data, now) {
    var day = dayKey(now), week = weekKey(now);
    if (data.week !== week) {
        data.week = week; data.weekTotalMinutes = 0; data.categories = {};
        data.apps.forEach(function(a) { a.weekMinutes = 0; });
    }
    if (data.day !== day) {
        data.day = day; data.todayMinutes = 0; data.todayCategories = {};
        data.apps.forEach(function(a) { a.todayMinutes = 0; });
    }
}
function add(data, cls, seconds, now) {
    rollover(data, now);
    if (!cls || !(seconds > 0)) return;
    var app = data.apps.find(function(a) { return String(a.class || "").toLowerCase() === cls; });
    if (!app) {
        app = { id: cls, name: cls, class: cls, category: "Other", categoryKey: "tools", icon: "apps", weekMinutes: 0, todayMinutes: 0 };
        data.apps.push(app);
    }
    var minutes = seconds / 60, key = app.categoryKey || "tools";
    app.weekMinutes = (Number(app.weekMinutes) || 0) + minutes;
    app.todayMinutes = (Number(app.todayMinutes) || 0) + minutes;
    data.weekTotalMinutes = (Number(data.weekTotalMinutes) || 0) + minutes;
    data.todayMinutes = (Number(data.todayMinutes) || 0) + minutes;
    data.categories[key] = (Number(data.categories[key]) || 0) + minutes;
    data.todayCategories[key] = (Number(data.todayCategories[key]) || 0) + minutes;
}
