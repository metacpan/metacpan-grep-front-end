/**
 * grepcpan.js — grep.metacpan.org application logic
 *
 * Extracted from the monolithic bundled JS. Contains only
 * the code that this application actually uses.
 */

/* Loading overlay shown while search is in progress.
 * Safari stops rendering once form submission starts, so we must
 * ensure the overlay is painted BEFORE navigation begins.
 * Strategy: prevent default submit, show overlay, wait for paint
 * via requestAnimationFrame, then submit programmatically.
 */
function doGrepping() {
  var container = document.getElementById('firstcontainer');
  var overlay = document.getElementById('overlay');
  if (container) container.style.display = 'none';
  if (overlay) overlay.hidden = false;

  /* Find the form and defer submission so the browser can paint first */
  var form = document.getElementById('search-form')
    || document.querySelector('form[action="/search"]');
  if (form) {
    requestAnimationFrame(function() {
      requestAnimationFrame(function() {
        form.submit();
      });
    });
    return false; /* prevent default submission; we submit after paint */
  }
  return true; /* fallback: submit normally if form not found */
}

/* Application namespace */
var MetaCPANGrep = {
  defaultIgnoreList: "*.PL, /t/*, ppport.h, META.*, /inc/*, /local/*, *.md, *.json, *.yaml, *.yml, *.conf, cpanfile*, LICENSE, MANIFEST*, INSTALL, Changes, Copying, *.SKIP, *.ini, README, *.xml, *.js, .git*",
  defaultFilterList: "*.pm, *.t",

  homepageSetup: function() {
    var qft = document.getElementById('qft');
    var ignoreInput = document.getElementById('ignore-files-input');
    if (qft) qft.value = this.defaultFilterList;
    if (ignoreInput) ignoreInput.placeholder = this.defaultIgnoreList;
  },

  updateIgnoreListCheckbox: function() {
    var ignoreInput = document.getElementById('ignore-files-input');
    var checkbox = document.getElementById('ci-default-excludes');
    if (ignoreInput && checkbox) {
      checkbox.checked = this.isDefaultIgnoreList(ignoreInput.value);
    }
  },

  isDefaultIgnoreList: function(currentValue) {
    return currentValue === this.defaultIgnoreList;
  },

  perlFilterList: "*.pm, *.pl, *.t, *.pod, *.PL",

  /* Toggle the file-type filter between the Perl file list and empty */
  setupPerlFilter: function() {
    var filetypeInput = document.getElementById('qft');
    if (!filetypeInput) return;
    filetypeInput.value = this.isPerlFilterList(filetypeInput.value) ? "" : this.perlFilterList;
  },

  isPerlFilterList: function(currentValue) {
    return currentValue === this.perlFilterList;
  },

  inputSelectors: [
    'ignore-files-input',
    'search-input',
    'qft',
    'qd',
  ],

  globalSetup: function() {
    this.inputSelectors.forEach(function(id) {
      var el = document.getElementById(id);
      if (!el) return;
      el.setAttribute('autocomplete', 'off');
      el.setAttribute('autocorrect', 'off');
      el.setAttribute('autocapitalize', 'off');
      el.setAttribute('spellcheck', 'false');
    });
    var qft = document.getElementById('qft');
    if (qft) qft.placeholder = this.defaultFilterList;
  },
};

/* Keyboard shortcut: press 's' to focus search input */
document.addEventListener('keydown', function(e) {
  /* Don't intercept if user is typing in an input/textarea */
  var tag = e.target.tagName;
  if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
  if (e.key === 's' || e.keyCode === 83) {
    var searchInput = document.getElementById('search-input');
    if (searchInput) {
      searchInput.focus();
      e.preventDefault();
    }
  }
});

/* Reload the page while a background search runs, with a countdown.
 * No reload for prefers-reduced-motion, and at most MAX_REFRESHES per URL:
 * the background grep times out after grepcpan.timeout.grep_search (900 s). */
var REFRESH_SECONDS = 5;
var MAX_REFRESHES = 900 / REFRESH_SECONDS;

function setupAutoRefresh() {
  var notice = document.querySelector('[data-search-in-progress]');
  var countdown = notice && notice.querySelector('[data-refresh-countdown]');
  var key = 'grepcpan-refresh:' + window.location.href;
  if (!countdown) {
    sessionStorage.removeItem(key);
    return;
  }
  if (window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;

  var count = parseInt(sessionStorage.getItem(key), 10) || 0;
  if (count >= MAX_REFRESHES) {
    sessionStorage.removeItem(key);
    countdown.textContent = 'The search is still running: refresh the page to see more.';
    return;
  }

  var remaining = REFRESH_SECONDS;
  var show = function() {
    countdown.textContent = 'Refreshing in ' + remaining + ' second' + (remaining === 1 ? '' : 's') + '.';
  };
  show();
  var timer = setInterval(function() {
    remaining--;
    if (remaining > 0) return show();
    clearInterval(timer);
    sessionStorage.setItem(key, String(count + 1));
    window.location.reload();
  }, 1000);

  /* Never reload over what the user started: a new search, a link, typing in the form */
  var stop = function() { clearInterval(timer); };
  document.addEventListener('submit', stop, true);
  window.addEventListener('pagehide', stop);
  document.addEventListener('click', function(e) {
    if (e.target.closest && e.target.closest('a[href]')) stop();
  }, true);
  /* 'input', not 'focusin': the search box has autofocus, so focus alone would always pause */
  document.addEventListener('input', function() {
    stop();
    countdown.textContent = 'Auto-refresh paused.';
  });
}

/* Initialize on DOM ready */
document.addEventListener('DOMContentLoaded', function() {
  if (document.querySelector('[data-homepage]')) MetaCPANGrep.homepageSetup();

  /* Event handlers live here, not in HTML attributes, so the CSP can forbid inline script */
  var searchForm = document.getElementById('search-form');
  if (searchForm) {
    searchForm.addEventListener('submit', function(e) {
      if (!doGrepping()) e.preventDefault();
    });
  }
  var perlFilter = document.getElementById('ci-perl-filter');
  if (perlFilter) {
    perlFilter.addEventListener('click', function() { MetaCPANGrep.setupPerlFilter(); });
  }

  MetaCPANGrep.globalSetup();
  MetaCPANGrep.updateIgnoreListCheckbox();
  setupAutoRefresh();

  var ignoreInput = document.getElementById('ignore-files-input');
  if (ignoreInput) {
    ignoreInput.addEventListener('input', function() {
      MetaCPANGrep.updateIgnoreListCheckbox();
    });
  }

  var excludeCheckbox = document.getElementById('ci-default-excludes');
  if (excludeCheckbox) {
    excludeCheckbox.addEventListener('change', function() {
      var input = document.getElementById('ignore-files-input');
      if (!input) return;
      input.value = this.checked ? MetaCPANGrep.defaultIgnoreList : '';
    });
  }
});
