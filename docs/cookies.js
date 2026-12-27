/* Infiltrado · Preferencias de cookies y almacenamiento
 * Vanilla JS, sin dependencias ni rastreadores externos.
 * No establece cookies: solo guarda la elección en localStorage bajo `infiltrado_cookie_prefs`.
 */
(function () {
  'use strict';

  var STORAGE_KEY = 'infiltrado_cookie_prefs';
  var VERSION = 1;
  var STYLE_ID = 'ifk-cookie-styles';

  var defaults = {
    essential: true,
    preferences: false,
    analytics: false
  };

  var state = null;
  var bar = null;
  var overlay = null;
  var modal = null;
  var inputs = {};
  var lastFocused = null;
  var barWasVisible = false;
  var previousBodyOverflow = '';

  function normalize(prefs) {
    return {
      essential: true,
      preferences: !!(prefs && prefs.preferences === true),
      analytics: !!(prefs && prefs.analytics === true)
    };
  }

  function readStored() {
    try {
      var raw = window.localStorage.getItem(STORAGE_KEY);
      if (!raw) return null;
      var parsed = JSON.parse(raw);
      if (!parsed || typeof parsed !== 'object') return null;
      if (typeof parsed.preferences !== 'boolean' && typeof parsed.analytics !== 'boolean') return null;
      return normalize(parsed);
    } catch (error) {
      return null;
    }
  }

  function writeStored(prefs) {
    var clean = normalize(prefs);
    var payload = {
      version: VERSION,
      essential: true,
      preferences: clean.preferences,
      analytics: clean.analytics,
      updatedAt: new Date().toISOString()
    };
    try {
      window.localStorage.setItem(STORAGE_KEY, JSON.stringify(payload));
    } catch (error) {
      /* Si localStorage no está disponible, la elección vale solo para esta visita. */
    }
    return clean;
  }

  function injectStyles() {
    if (document.getElementById(STYLE_ID)) return;

    var style = document.createElement('style');
    style.id = STYLE_ID;
    style.textContent = [
      '.ifk-cookie-bar[hidden], .ifk-cookie-overlay[hidden] { display: none !important; }',
      '.ifk-cookie-bar {',
      '  position: fixed; left: 50%; bottom: max(16px, env(safe-area-inset-bottom));',
      '  transform: translateX(-50%); width: min(100% - 28px, 980px); z-index: 9990;',
      '  background: #FFFCF7; color: #16161A; border: 1px solid rgba(22, 22, 26, 0.16);',
      '  border-radius: 20px; padding: 16px 18px;',
      '  box-shadow: 0 18px 44px rgba(22, 22, 26, 0.22), 0 2px 8px rgba(58, 42, 24, 0.10);',
      '  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;',
      '  font-size: 14px; line-height: 1.5; -webkit-font-smoothing: antialiased;',
      '  animation: ifk-cookie-rise 0.28s ease-out;',
      '}',
      '.ifk-cookie-bar__inner { display: flex; align-items: center; justify-content: space-between; gap: 16px 20px; flex-wrap: wrap; }',
      '.ifk-cookie-bar__copy { flex: 1 1 300px; min-width: 0; }',
      '.ifk-cookie-bar__eyebrow { margin: 0 0 4px; color: #D63826; font-size: 11px; font-weight: 800; letter-spacing: 0.14em; text-transform: uppercase; }',
      '.ifk-cookie-bar__text { margin: 0; color: #5F594F; font-size: 13.5px; line-height: 1.5; }',
      '.ifk-cookie-bar__text a { color: #D63826; text-underline-offset: 2px; }',
      '.ifk-cookie-bar__text a:hover { color: #16161A; }',
      '.ifk-cookie-bar__actions { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; }',
      '.ifk-btn {',
      '  appearance: none; -webkit-appearance: none; border: 1px solid transparent; border-radius: 999px;',
      '  min-height: 42px; padding: 9px 15px; font: inherit; font-size: 13px; font-weight: 750;',
      '  line-height: 1.2; cursor: pointer; text-decoration: none;',
      '  transition: transform 0.15s ease, box-shadow 0.15s ease, background 0.15s ease, color 0.15s ease;',
      '}',
      '.ifk-btn:hover { transform: translateY(-1px); }',
      '.ifk-btn:focus-visible { outline: 2px solid #174D38; outline-offset: 2px; }',
      '.ifk-btn--primary { background: #D63826; color: #F7F3EB; box-shadow: 0 6px 14px rgba(214, 56, 38, 0.25); }',
      '.ifk-btn--primary:hover { background: #bf2f1f; color: #F7F3EB; }',
      '.ifk-btn--secondary { background: #F7F3EB; color: #16161A; border-color: rgba(22, 22, 26, 0.16); }',
      '.ifk-btn--secondary:hover { color: #16161A; border-color: rgba(22, 22, 26, 0.30); }',
      '.ifk-btn--ghost { background: transparent; color: #16161A; border-color: rgba(22, 22, 26, 0.22); }',
      '.ifk-btn--ghost:hover { background: rgba(22, 22, 26, 0.05); color: #16161A; }',
      '.ifk-cookie-overlay {',
      '  position: fixed; inset: 0; z-index: 9999; display: grid; place-items: center;',
      '  padding: 20px; overflow-y: auto; background: rgba(22, 22, 26, 0.58);',
      '  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;',
      '  font-size: 15px; line-height: 1.5; color: #16161A; -webkit-font-smoothing: antialiased;',
      '  animation: ifk-cookie-fade 0.2s ease-out;',
      '}',
      '.ifk-cookie-modal {',
      '  width: min(100%, 580px); max-height: calc(100vh - 40px); overflow-y: auto;',
      '  background: #F7F3EB; color: #16161A; border: 1px solid rgba(22, 22, 26, 0.14);',
      '  border-radius: 24px; padding: 26px; box-shadow: 0 28px 70px rgba(0, 0, 0, 0.34); outline: none;',
      '}',
      '.ifk-cookie-modal__head { display: flex; align-items: flex-start; justify-content: space-between; gap: 16px; margin-bottom: 10px; }',
      '.ifk-cookie-modal__head .ifk-cookie-bar__eyebrow { margin-bottom: 6px; }',
      '.ifk-cookie-modal h2 {',
      '  margin: 0; color: #16161A; font-family: "Iowan Old Style", "Palatino Linotype", Palatino, Georgia, serif;',
      '  font-size: clamp(1.5rem, 4vw, 1.9rem); font-weight: 700; line-height: 1.12; letter-spacing: -0.015em;',
      '}',
      '.ifk-cookie-close {',
      '  flex: none; appearance: none; -webkit-appearance: none; display: grid; place-items: center;',
      '  width: 38px; height: 38px; border-radius: 50%; border: 1px solid rgba(22, 22, 26, 0.16);',
      '  background: #FFFCF7; color: #16161A; font: inherit; font-size: 22px; line-height: 1; cursor: pointer;',
      '}',
      '.ifk-cookie-close:hover { color: #D63826; }',
      '.ifk-cookie-close:focus-visible { outline: 2px solid #174D38; outline-offset: 2px; }',
      '.ifk-cookie-modal__intro { margin: 0 0 18px; color: #5F594F; font-size: 14.5px; line-height: 1.55; }',
      '.ifk-cookie-options { display: grid; border: 1px solid rgba(22, 22, 26, 0.12); border-radius: 16px; background: #FFFCF7; overflow: hidden; }',
      '.ifk-cookie-option { display: flex; align-items: flex-start; justify-content: space-between; gap: 16px; padding: 15px 16px; border-bottom: 1px solid rgba(22, 22, 26, 0.09); cursor: pointer; }',
      '.ifk-cookie-option:last-child { border-bottom: 0; }',
      '.ifk-cookie-option__copy { min-width: 0; }',
      '.ifk-cookie-option__copy strong { display: block; margin-bottom: 3px; color: #16161A; font-size: 14.5px; font-weight: 750; line-height: 1.3; }',
      '.ifk-cookie-option__copy span { display: block; color: #5F594F; font-size: 13px; line-height: 1.45; }',
      '.ifk-switch { position: relative; flex: none; display: inline-flex; width: 46px; height: 28px; margin-top: 2px; }',
      '.ifk-switch input { position: absolute; inset: 0; z-index: 1; width: 100%; height: 100%; margin: 0; opacity: 0; cursor: pointer; }',
      '.ifk-switch input:disabled { cursor: not-allowed; }',
      '.ifk-switch__track { position: absolute; inset: 0; border-radius: 999px; background: rgba(22, 22, 26, 0.18); transition: background 0.18s ease; }',
      '.ifk-switch__track::after {',
      '  content: ""; position: absolute; top: 3px; left: 3px; width: 22px; height: 22px; border-radius: 50%;',
      '  background: #FFFCF7; box-shadow: 0 1px 3px rgba(0, 0, 0, 0.25); transition: transform 0.18s ease;',
      '}',
      '.ifk-switch input:checked + .ifk-switch__track { background: #D63826; }',
      '.ifk-switch input:checked + .ifk-switch__track::after { transform: translateX(18px); }',
      '.ifk-switch input:disabled + .ifk-switch__track { opacity: 0.7; }',
      '.ifk-switch input:focus-visible + .ifk-switch__track { outline: 2px solid #174D38; outline-offset: 3px; }',
      '.ifk-cookie-modal__note { margin: 14px 0 0; color: #8B8376; font-size: 12.5px; line-height: 1.5; }',
      '.ifk-cookie-modal__note a { color: #D63826; text-underline-offset: 2px; }',
      '.ifk-cookie-modal__actions { display: flex; flex-wrap: wrap; justify-content: flex-end; gap: 10px; margin-top: 20px; }',
      '@keyframes ifk-cookie-rise { from { opacity: 0; transform: translate(-50%, 12px); } to { opacity: 1; transform: translate(-50%, 0); } }',
      '@keyframes ifk-cookie-fade { from { opacity: 0; } to { opacity: 1; } }',
      '@media (max-width: 640px) {',
      '  .ifk-cookie-bar { left: 10px; right: 10px; bottom: max(10px, env(safe-area-inset-bottom)); transform: none; width: auto; border-radius: 18px; padding: 14px; animation: none; }',
      '  .ifk-cookie-bar__actions { width: 100%; }',
      '  .ifk-cookie-bar__actions .ifk-btn { flex: 1 1 auto; }',
      '  .ifk-cookie-overlay { padding: 12px; align-items: end; }',
      '  .ifk-cookie-modal { padding: 20px 18px; border-radius: 20px; max-height: calc(100vh - 24px); }',
      '  .ifk-cookie-option { padding: 13px 14px; gap: 12px; }',
      '}',
      '@media (max-width: 420px) {',
      '  .ifk-cookie-modal__actions .ifk-btn { flex: 1 1 auto; }',
      '}',
      '@media (prefers-reduced-motion: reduce) {',
      '  .ifk-cookie-bar, .ifk-cookie-overlay { animation: none; }',
      '  .ifk-btn, .ifk-switch__track, .ifk-switch__track::after { transition: none; }',
      '}'
    ].join('\n');

    document.head.appendChild(style);
  }

  function buildUi() {
    if (bar || overlay) return;

    /* Barra inferior no intrusiva (primera visita) */
    bar = document.createElement('div');
    bar.className = 'ifk-cookie-bar';
    bar.setAttribute('role', 'region');
    bar.setAttribute('aria-label', 'Preferencias de cookies');
    bar.hidden = true;
    bar.innerHTML = [
      '<div class="ifk-cookie-bar__inner">',
      '  <div class="ifk-cookie-bar__copy">',
      '    <p class="ifk-cookie-bar__eyebrow">Privacidad · Sin rastreo</p>',
      '    <p class="ifk-cookie-bar__text">Solo usamos almacenamiento esencial para recordar tus preferencias. Tú decides si activas preferencias de visualización o métricas anónimas. <a href="privacy.html">Saber más</a>.</p>',
      '  </div>',
      '  <div class="ifk-cookie-bar__actions">',
      '    <button type="button" class="ifk-btn ifk-btn--ghost" data-ifk-action="configure">Configurar preferencias</button>',
      '    <button type="button" class="ifk-btn ifk-btn--secondary" data-ifk-action="essential">Solo esenciales</button>',
      '    <button type="button" class="ifk-btn ifk-btn--primary" data-ifk-action="all">Aceptar todas</button>',
      '  </div>',
      '</div>'
    ].join('');

    /* Modal granular de Preferencias de Cookies */
    overlay = document.createElement('div');
    overlay.className = 'ifk-cookie-overlay';
    overlay.hidden = true;
    overlay.innerHTML = [
      '<div class="ifk-cookie-modal" role="dialog" aria-modal="true" aria-labelledby="ifk-cookie-title" aria-describedby="ifk-cookie-desc" tabindex="-1">',
      '  <div class="ifk-cookie-modal__head">',
      '    <div>',
      '      <p class="ifk-cookie-bar__eyebrow">EverFolk Studio · Infiltrado</p>',
      '      <h2 id="ifk-cookie-title">Preferencias de Cookies</h2>',
      '    </div>',
      '    <button type="button" class="ifk-cookie-close" data-ifk-action="close" aria-label="Cerrar preferencias de cookies">×</button>',
      '  </div>',
      '  <p class="ifk-cookie-modal__intro" id="ifk-cookie-desc">Elige qué almacenamiento puede usar esta web. No usamos cookies de terceros ni rastreadores, y nada opcional se activa hasta que guardas tu selección.</p>',
      '  <div class="ifk-cookie-options">',
      '    <label class="ifk-cookie-option" for="ifk-pref-essential">',
      '      <span class="ifk-cookie-option__copy">',
      '        <strong>Cookies técnicas y almacenamiento esencial</strong>',
      '        <span>Siempre activas — necesarias para recordar tus preferencias.</span>',
      '      </span>',
      '      <span class="ifk-switch">',
      '        <input id="ifk-pref-essential" type="checkbox" data-ifk-pref="essential" checked disabled aria-label="Cookies técnicas y almacenamiento esencial (siempre activas)">',
      '        <span class="ifk-switch__track" aria-hidden="true"></span>',
      '      </span>',
      '    </label>',
      '    <label class="ifk-cookie-option" for="ifk-pref-preferences">',
      '      <span class="ifk-cookie-option__copy">',
      '        <strong>Preferencias de visualización</strong>',
      '        <span>Permiten recordar tus preferencias de vista o idioma en esta web. Desactivadas por defecto.</span>',
      '      </span>',
      '      <span class="ifk-switch">',
      '        <input id="ifk-pref-preferences" type="checkbox" data-ifk-pref="preferences" aria-label="Preferencias de visualización">',
      '        <span class="ifk-switch__track" aria-hidden="true"></span>',
      '      </span>',
      '    </label>',
      '    <label class="ifk-cookie-option" for="ifk-pref-analytics">',
      '      <span class="ifk-cookie-option__copy">',
      '        <strong>Métricas de uso anónimas</strong>',
      '        <span>Ayudarían a entender el uso de forma agregada. Actualmente no se recopila analítica. Desactivadas por defecto.</span>',
      '      </span>',
      '      <span class="ifk-switch">',
      '        <input id="ifk-pref-analytics" type="checkbox" data-ifk-pref="analytics" aria-label="Métricas de uso anónimas">',
      '        <span class="ifk-switch__track" aria-hidden="true"></span>',
      '      </span>',
      '    </label>',
      '  </div>',
      '  <p class="ifk-cookie-modal__note">Esta web no instala cookies ni carga scripts de terceros. Tu elección se guarda solo en el almacenamiento local de tu navegador. Más detalles en la <a href="privacy.html">Política de Privacidad</a>.</p>',
      '  <div class="ifk-cookie-modal__actions">',
      '    <button type="button" class="ifk-btn ifk-btn--primary" data-ifk-action="save">Guardar selección</button>',
      '  </div>',
      '</div>'
    ].join('');

    document.body.appendChild(bar);
    document.body.appendChild(overlay);

    modal = overlay.querySelector('.ifk-cookie-modal');
    inputs.essential = overlay.querySelector('[data-ifk-pref="essential"]');
    inputs.preferences = overlay.querySelector('[data-ifk-pref="preferences"]');
    inputs.analytics = overlay.querySelector('[data-ifk-pref="analytics"]');

    bar.querySelector('[data-ifk-action="configure"]').addEventListener('click', openPrefs);
    bar.querySelector('[data-ifk-action="essential"]').addEventListener('click', function () {
      persist({ preferences: false, analytics: false });
    });
    bar.querySelector('[data-ifk-action="all"]').addEventListener('click', function () {
      persist({ preferences: true, analytics: true });
    });

    overlay.querySelector('[data-ifk-action="close"]').addEventListener('click', function () {
      closePrefs(true);
    });
    overlay.querySelector('[data-ifk-action="save"]').addEventListener('click', function () {
      persist({
        preferences: inputs.preferences.checked,
        analytics: inputs.analytics.checked
      });
    });
    overlay.addEventListener('click', function (event) {
      if (event.target === overlay) closePrefs(true);
    });

    document.addEventListener('keydown', function (event) {
      if (!overlay || overlay.hidden) return;
      if (event.key === 'Escape') {
        event.preventDefault();
        closePrefs(true);
      } else if (event.key === 'Tab') {
        trapFocus(event);
      }
    });
  }

  function trapFocus(event) {
    if (!modal) return;
    var focusables = modal.querySelectorAll('button:not([disabled]), input:not([disabled]), a[href], [tabindex]:not([tabindex="-1"])');
    if (!focusables.length) return;
    var first = focusables[0];
    var last = focusables[focusables.length - 1];
    if (event.shiftKey && (document.activeElement === first || document.activeElement === modal)) {
      event.preventDefault();
      last.focus();
    } else if (!event.shiftKey && document.activeElement === last) {
      event.preventDefault();
      first.focus();
    }
  }

  function syncInputs() {
    var prefs = state || defaults;
    if (inputs.preferences) inputs.preferences.checked = prefs.preferences === true;
    if (inputs.analytics) inputs.analytics.checked = prefs.analytics === true;
  }

  function openPrefs(event) {
    if (event && typeof event.preventDefault === 'function') event.preventDefault();
    if (!overlay) return;
    lastFocused = document.activeElement;
    barWasVisible = !!(bar && !bar.hidden);
    if (bar) bar.hidden = true;
    syncInputs();
    previousBodyOverflow = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    overlay.hidden = false;
    if (modal) modal.focus();
  }

  function closePrefs(restoreBar) {
    if (!overlay || overlay.hidden) return;
    overlay.hidden = true;
    document.body.style.overflow = previousBodyOverflow || '';
    if (restoreBar && barWasVisible && !readStored()) {
      bar.hidden = false;
    }
    if (lastFocused && typeof lastFocused.focus === 'function') {
      lastFocused.focus();
    }
  }

  function persist(prefs) {
    var normalized = writeStored(prefs);
    state = normalized;
    if (bar) bar.hidden = true;
    closePrefs(false);
    try {
      window.dispatchEvent(new CustomEvent('infiltrado:cookie-prefs', {
        detail: {
          essential: true,
          preferences: normalized.preferences,
          analytics: normalized.analytics
        }
      }));
    } catch (error) {
      /* CustomEvent no disponible: no es crítico. */
    }
  }

  function bindFooterTriggers() {
    var triggers = document.querySelectorAll('[data-cookie-prefs]');
    for (var i = 0; i < triggers.length; i++) {
      if (triggers[i].getAttribute('data-cookie-bound') === 'true') continue;
      triggers[i].setAttribute('data-cookie-bound', 'true');
      triggers[i].addEventListener('click', openPrefs);
    }
  }

  function init() {
    injectStyles();
    buildUi();
    bindFooterTriggers();
    state = readStored();
    if (!state) {
      if (bar) bar.hidden = false;
    }
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }

  window.InfiltradoCookies = {
    open: openPrefs,
    getPreferences: function () {
      return normalize(readStored() || defaults);
    },
    hasStoredPreferences: function () {
      return !!readStored();
    }
  };
})();
