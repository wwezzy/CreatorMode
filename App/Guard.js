(() => {
  'use strict';
  const rules = __RULES__, strict = __STRICT__;
  const deny = rules.denied.map(r => new RegExp(r));
  const allow = new Map(Object.entries(rules.routes).map(([host, patterns]) =>
    [host, patterns.map(r => new RegExp(r))]));
  function permits(target) {
    try {
      const u = new URL(target, location.href);
      const host = u.hostname;
      if (u.protocol !== 'https:' || u.port || u.username || u.password || !allow.has(host)) return false;
      const path = decodeURIComponent(u.pathname).toLowerCase();
      if (/[%\\?#\u0000-\u001f\u007f-\u009f]|\/{2}|(?:^|\/)\.{1,2}(?:\/|$)/.test(path)) return false;
      if (path === '/' && host !== 'studio.youtube.com') return false;
      if (deny.some(r => r.test(path))) return false;
      return (!strict && host !== 'accounts.google.com') || allow.get(host).some(r => r.test(path));
    } catch { return false; }
  }
  const report = () => window.webkit?.messageHandlers?.blocked?.postMessage(1);
  // Keep login forms, query parameters, cookies and media data inside the website.
  for (const method of ['pushState', 'replaceState']) {
    const original = history[method];
    history[method] = function (...args) {
      if (args[2] != null && !permits(args[2])) { report(); return; }
      const result = Reflect.apply(original, this, args);
      check();
      return result;
    };
  }
  document.addEventListener('click', e => {
    const link = e.composedPath().find(n => n.tagName === 'A' && n.hasAttribute('href'));
    if (link && !permits(link.href)) {
      e.preventDefault(); e.stopImmediatePropagation(); report();
    }
  }, true);

  const style = document.createElement('style');
  style.textContent = (location.hostname === 'accounts.google.com' ? '' : rules.css) + '\nhtml[data-cm-block] {visibility:hidden!important}';
  let last = '', scheduled = false;
  function check() {
    const root = document.documentElement;
    if (!root) return;
    if (!style.isConnected) (document.head || root).appendChild(style);
    if (!permits(location.href)) {
      root.setAttribute('data-cm-block', '');
      document.querySelectorAll('video,audio').forEach(m => { if (!m.paused) m.pause(); });
      if (last !== location.pathname) report();
    } else {
      root.removeAttribute('data-cm-block');
    }
    last = location.pathname;
  }
  function queue() {
    if (!scheduled) {
      scheduled = true;
      queueMicrotask(() => { scheduled = false; check(); });
    }
  }
  new MutationObserver(queue).observe(document, {subtree:true, childList:true,
    attributes:true, attributeFilter:['href','data-e2e','page-subtype']});
  for (const event of ['popstate','pageshow','hashchange','yt-navigate-finish','visibilitychange']) {
    window.addEventListener(event, check, true);
  }
  setInterval(() => { if (last !== location.pathname || !style.isConnected) check(); }, 500);
  check();
})();
