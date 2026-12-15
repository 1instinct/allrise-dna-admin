// The header's colour-mode button (_color_mode_toggle.html.erb): each press cycles
// Match device -> Light -> Dark, applies it at once and saves it in this browser.
// _theme_variables.html.erb reads the saved choice before the page draws.
(function () {
  var KEY = 'dnaAdminColorMode';
  var ORDER = ['system', 'light', 'dark'];
  var LABELS = {
    system: 'Color mode: match device',
    light: 'Color mode: light',
    dark: 'Color mode: dark'
  };

  function currentMode() {
    var mode = document.documentElement.getAttribute('data-color-mode');
    return ORDER.indexOf(mode) === -1 ? 'system' : mode;
  }

  // The browser bar colour (meta theme-color): the head renders one per device mode;
  // a forced mode shows the header's own colour instead.
  function updateThemeColor(mode) {
    var metas = document.querySelectorAll('meta[name="theme-color"]');
    var surface = getComputedStyle(document.documentElement).getPropertyValue('--admin-surface').trim();
    for (var i = 0; i < metas.length; i++) {
      var meta = metas[i];
      if (!meta.hasAttribute('data-original')) meta.setAttribute('data-original', meta.getAttribute('content'));
      meta.setAttribute('content', mode === 'system' || !surface ? meta.getAttribute('data-original') : surface);
    }
  }

  function label(mode) {
    var button = document.getElementById('colorModeToggle');
    if (!button) return;
    button.setAttribute('aria-label', LABELS[mode]);
    button.setAttribute('title', LABELS[mode]);
  }

  function apply(mode) {
    var root = document.documentElement;
    root.setAttribute('data-color-mode', mode);
    if (mode === 'system') root.removeAttribute('data-theme');
    else root.setAttribute('data-theme', mode);
    label(mode);
    updateThemeColor(mode);
  }

  document.addEventListener('click', function (event) {
    var button = event.target.closest && event.target.closest('#colorModeToggle');
    if (!button) return;
    var next = ORDER[(ORDER.indexOf(currentMode()) + 1) % ORDER.length];
    try { window.localStorage.setItem(KEY, next); } catch (e) {}
    apply(next);
  });

  function init() {
    label(currentMode());
    if (currentMode() !== 'system') updateThemeColor(currentMode());
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();
