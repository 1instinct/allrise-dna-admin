(function() {
  'use strict';

  // Font stylesheets already on the page (the saved theme's, and any the preview added).
  function fontLoaded(url) {
    return Array.prototype.some.call(document.querySelectorAll('link[rel="stylesheet"]'), function(link) {
      return link.href === url;
    });
  }

  // Loads a chosen font's Google Fonts stylesheet (from the option's data-font-url) so the
  // preview shows the font itself rather than its fallback.
  function loadFont(url) {
    if (!url || fontLoaded(url)) return;
    var link = document.createElement('link');
    link.rel = 'stylesheet';
    link.href = url;
    document.head.appendChild(link);
  }

  function initThemeEditor() {
    var form = document.getElementById('theme-editor-form');
    if (!form) return;

    var preview = document.getElementById('theme-preview');
    if (!preview) return;

    // The selected option's CSS stack (quoted where CSS needs it) and stylesheet.
    function fontChoice(name) {
      var select = form.querySelector('[name="admin_theme[' + name + ']"]');
      var option = select && select.options[select.selectedIndex];
      if (!option || !option.value) return null;
      loadFont(option.getAttribute('data-font-url'));
      return option.getAttribute('data-font-stack') || option.value;
    }

    function renderPreview() {
      var p = getValues();
      var accent = 'font-family:' + p.accent_font + ';' + (p.accent_pixel ? ' font-size-adjust:0.64; font-synthesis:none; letter-spacing:0;' : '');
      preview.style.background = p.background_color;
      preview.style.color = p.text_color;
      preview.style.fontFamily = p.font_family;
      preview.innerHTML =
        '<div style="display:flex; min-height: 280px;">' +
          '<div style="width: 140px; background:' + p.sidebar_color + '; border-right: 1px solid rgba(255,255,255,0.08); padding: 12px 8px;">' +
            '<div style="font-weight:600; font-size:11px; color:' + p.text_color + '; margin-bottom:16px; padding: 4px;">&#9776; Admin</div>' +
            '<div style="padding:6px 8px; margin-bottom:4px; border-radius:' + p.border_radius + '; background: linear-gradient(135deg, ' + p.primary_color + '1a, transparent); border-left: 2px solid ' + p.primary_color + '; color:' + p.primary_color + '; font-size:11px;">Dashboard</div>' +
            '<div style="display:flex; align-items:center; justify-content:space-between; gap:4px; padding:6px 8px; margin-bottom:4px; border-radius:' + p.border_radius + '; color: #94a3b8; font-size:11px;">Orders' +
              '<span data-preview-accent style="' + accent + ' background:#ef4444; color:#fff; border-radius:99px; padding:1px 6px; font-size:9px;">3</span></div>' +
            '<div style="padding:6px 8px; margin-bottom:4px; border-radius:' + p.border_radius + '; color: #94a3b8; font-size:11px;">Products</div>' +
            '<div style="padding:6px 8px; border-radius:' + p.border_radius + '; color: #94a3b8; font-size:11px;">Settings</div>' +
          '</div>' +
          '<div style="flex:1; min-width:0; padding:16px;">' +
            '<div style="font-weight:600; font-size:14px; letter-spacing:-0.02em; margin-bottom:12px; color:' + p.text_color + ';">Dashboard</div>' +
            '<div style="background:' + p.surface_color + '; border: 1px solid rgba(255,255,255,0.08); border-radius:' + p.border_radius + '; overflow:hidden; margin-bottom:12px;">' +
              '<div data-preview-accent style="' + accent + ' padding:8px 12px; font-size:10px; text-transform:uppercase; letter-spacing:0.05em; color:#94a3b8; background: #232340;">Recent orders</div>' +
              '<div style="display:flex; align-items:center; gap:6px; padding:8px 12px; font-size:11px; border-bottom: 1px solid rgba(255,255,255,0.08);">Starter Kit &middot; Apr 24' +
                '<span data-preview-accent style="' + accent + ' margin-left:auto; background:rgba(34,197,94,0.15); color:#4ade80; border-radius:99px; padding:1px 7px; font-size:9px; text-transform:uppercase;">Paid</span></div>' +
              '<div style="display:flex; align-items:center; gap:6px; padding:8px 12px; font-size:11px;">Replacement &middot; Apr 20' +
                '<span data-preview-accent style="' + accent + ' margin-left:auto; background:rgba(234,179,8,0.15); color:#facc15; border-radius:99px; padding:1px 7px; font-size:9px; text-transform:uppercase;">Pending</span></div>' +
            '</div>' +
            '<button type="button" tabindex="-1" style="font-family:inherit; background: linear-gradient(135deg, ' + p.primary_color + ', ' + p.secondary_color + '); color: white; border: none; padding: 6px 16px; border-radius:' + p.border_radius + '; font-size:12px; cursor:default;">Save Changes</button>' +
            '<div style="margin-top:12px; background:' + p.surface_color + '; border:1px solid rgba(255,255,255,0.08); border-radius:' + p.border_radius + '; padding:12px;">' +
              '<div data-preview-accent style="' + accent + ' font-size:11px; color:#94a3b8; text-transform:uppercase; letter-spacing:0.05em; margin-bottom:4px;">Revenue</div>' +
              '<div style="font-size:18px; font-weight:600; color:' + p.text_color + ';">$12,450</div>' +
              '<div data-preview-accent style="' + accent + ' font-size:10px; color:#94a3b8; margin-top:2px;">Updated 5 min ago</div>' +
            '</div>' +
          '</div>' +
        '</div>';
    }

    function getValues() {
      var font = fontChoice('font_family') || 'inherit';
      var accentSelect = form.querySelector('[name="admin_theme[accent_font_family]"]');
      var accentOption = accentSelect && accentSelect.options[accentSelect.selectedIndex];
      return {
        primary_color: getValue('primary_color'),
        secondary_color: getValue('secondary_color'),
        surface_color: getValue('surface_color'),
        background_color: getValue('background_color'),
        text_color: getValue('text_color'),
        sidebar_color: getValue('sidebar_color'),
        border_radius: form.querySelector('[name="admin_theme[border_radius]"]').value,
        font_family: font,
        accent_font: fontChoice('accent_font_family') || font,
        accent_pixel: !!(accentOption && accentOption.value && accentOption.getAttribute('data-font-kind') === 'pixel')
      };
    }

    function getValue(field) {
      var el = form.querySelector('#admin_theme_' + field);
      return el ? el.value : '';
    }

    // Sync color picker <-> text input
    form.querySelectorAll('input[type="color"]').forEach(function(picker) {
      var targetId = picker.getAttribute('data-target');
      var textInput = document.getElementById(targetId);
      if (!textInput) return;

      picker.addEventListener('input', function() {
        textInput.value = picker.value;
        renderPreview();
      });

      textInput.addEventListener('input', function() {
        if (/^#[0-9a-fA-F]{6}$/.test(textInput.value)) {
          picker.value = textInput.value;
        }
        renderPreview();
      });
    });

    // Other form inputs
    form.querySelectorAll('select, input[type="range"]').forEach(function(el) {
      el.addEventListener('input', renderPreview);
      el.addEventListener('change', renderPreview);
    });

    // The font selects are Select2 widgets, which report a choice with a jQuery 'change' event;
    // jQuery's trigger doesn't reach listeners added with addEventListener.
    if (window.jQuery) {
      window.jQuery(form).off('change.themeEditor').on('change.themeEditor', 'select', renderPreview);
    }

    renderPreview();
  }

  // Turbolinks-compatible
  document.addEventListener('turbolinks:load', initThemeEditor);
  document.addEventListener('DOMContentLoaded', initThemeEditor);
})();
