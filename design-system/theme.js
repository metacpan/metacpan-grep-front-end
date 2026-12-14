/* Theme toggle. A button with [data-theme-toggle] switches the page between
 * light and dark: it writes data-theme on <html> and keeps the choice in
 * localStorage. With no stored choice, the page follows the OS setting. */
(function () {
  var KEY = 'theme';
  var root = document.documentElement;
  var dark = window.matchMedia('(prefers-color-scheme: dark)');

  function stored() {
    try { return localStorage.getItem(KEY); } catch (e) { return null; }
  }

  function current() {
    return root.getAttribute('data-theme') || (dark.matches ? 'dark' : 'light');
  }

  function label() {
    var next = current() === 'dark' ? 'light' : 'dark';
    document.querySelectorAll('[data-theme-toggle]').forEach(function (b) {
      b.textContent = next === 'dark' ? 'Dark theme' : 'Light theme';
      b.setAttribute('aria-label', 'Switch to the ' + next + ' theme');
    });
  }

  var saved = stored();
  if (saved === 'light' || saved === 'dark') root.setAttribute('data-theme', saved);

  document.addEventListener('click', function (event) {
    if (!event.target.closest('[data-theme-toggle]')) return;
    var next = current() === 'dark' ? 'light' : 'dark';
    root.setAttribute('data-theme', next);
    try { localStorage.setItem(KEY, next); } catch (e) { /* private mode: no storage */ }
    label();
  });

  dark.addEventListener('change', label);
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', label);
  } else {
    label();
  }
})();
