/*
 * web-audit.js — measurable audit for the web skill's house rules.
 *
 * Usage (Playwright / Chrome eval): paste this whole file as the evaluated
 * expression, e.g.
 *   playwright-cli --raw eval "$(cat assets/web-audit.js)"
 * or page.evaluate(<file contents>). It is an IIFE returning a JSON-safe
 * object: font/weight budget, token-scale adherence, hover/cursor and
 * focus on clickables, link underline default, image format/dimensions/
 * oversize, icon hygiene, overflow, tap targets, contrast, and basics.
 * Thresholds mirror references/ui-tests.md; override per project with
 * data attributes on <html>, e.g.
 *   data-web-audit-weights="400,600,700" data-web-audit-max-families="2"
 * The qa skill's ui-audit.js (measurable layout layer) complements this
 * file; run both when qa is installed. Source-level checks (HTML entities,
 * inline styles/handlers, outline removal in CSS) live in
 * scripts/check-html.sh — the DOM cannot see them.
 */
(() => {
  'use strict';
  const MAX_SAMPLES = 25;
  const rootEl = document.documentElement;

  const numList = (name, fallback) => {
    const raw = rootEl.getAttribute(name);
    if (!raw) return fallback;
    const parsed = raw.split(',').map((s) => parseFloat(s.trim())).filter((n) => Number.isFinite(n));
    return parsed.length ? parsed : fallback;
  };
  const ALLOWED_WEIGHTS = numList('data-web-audit-weights', [400, 700]);
  const MAX_FAMILIES = parseFloat(rootEl.getAttribute('data-web-audit-max-families') || '3') || 3;

  const BOX = (el) => {
    const r = el.getBoundingClientRect();
    return { x: Math.round(r.x), y: Math.round(r.y), width: Math.round(r.width), height: Math.round(r.height) };
  };
  const visible = (el) => {
    const r = el.getBoundingClientRect();
    if (r.width === 0 || r.height === 0) return false;
    const cs = getComputedStyle(el);
    return cs.display !== 'none' && cs.visibility !== 'hidden' && Number(cs.opacity) > 0;
  };
  const label = (el) => {
    const cls = (el.className && typeof el.className === 'string') ? '.' + el.className.trim().split(/\s+/).join('.') : '';
    const sensitive = ['INPUT', 'TEXTAREA', 'SELECT'].includes(el.tagName) || el.isContentEditable ||
      (el.closest && el.closest('[data-qa-secret], [data-secret], [data-sensitive]'));
    const txt = sensitive ? '' : (el.innerText || '').trim().replace(/\s+/g, ' ').slice(0, 60);
    return el.tagName.toLowerCase() + cls + (txt ? ' "' + txt + '"' : '');
  };
  const parseColor = (s) => {
    const m = s && s.match(/rgba?\(([^)]+)\)/);
    if (!m) return null;
    const p = m[1].split(',').map((v) => parseFloat(v));
    return { r: p[0], g: p[1], b: p[2], a: p.length > 3 ? p[3] : 1 };
  };
  const luminance = (c) => {
    const f = (v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); };
    return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
  };
  const contrastOf = (fg, bg) => {
    const l1 = luminance(fg), l2 = luminance(bg);
    return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
  };
  const effectiveBg = (el) => {
    let node = el;
    while (node && node !== rootEl) {
      const c = parseColor(getComputedStyle(node).backgroundColor);
      if (c && c.a >= 1) return c;
      if (c && c.a === 0) { node = node.parentElement; continue; }
      if (c) return null;
      node = node.parentElement;
    }
    const b = parseColor(getComputedStyle(rootEl).backgroundColor);
    return b && b.a >= 1 ? b : { r: 255, g: 255, b: 255, a: 1 };
  };
  const rootFontPx = parseFloat(getComputedStyle(rootEl).fontSize) || 16;
  const tokenPx = (name) => {
    const raw = (getComputedStyle(rootEl).getPropertyValue(name) || '').trim();
    const v = parseFloat(raw);
    if (!Number.isFinite(v) || v <= 0) return null;
    if (raw.includes('rem')) return v * rootFontPx;
    if (raw.includes('%')) return (v / 100) * rootFontPx;
    return v;
  };

  const all = Array.from(document.querySelectorAll('body *')).filter(visible);
  const textEls = all.filter((el) => Array.from(el.childNodes).some((n) => n.nodeType === 3 && n.textContent.trim().length > 0));

  // --- Font budget: primary family per element + weights actually used ---
  const GENERIC = new Set(['serif', 'sans-serif', 'monospace', 'cursive', 'fantasy', 'system-ui', '-apple-system', 'ui-sans-serif', 'ui-serif', 'ui-monospace', 'ui-rounded', 'emoji', 'math', 'fangsong']);
  const families = new Map();
  const weights = new Map();
  const offBudgetWeights = [];
  for (const el of textEls) {
    const cs = getComputedStyle(el);
    const primary = (cs.fontFamily || '').split(',')[0].replace(/["']/g, '').trim().toLowerCase();
    if (primary) families.set(primary, (families.get(primary) || 0) + 1);
    const w = parseInt(cs.fontWeight, 10);
    if (Number.isFinite(w)) {
      weights.set(w, (weights.get(w) || 0) + 1);
      if (!ALLOWED_WEIGHTS.includes(w) && true) {
        offBudgetWeights.push({ element: label(el), weight: w, fontFamily: primary });
      }
    }
  }
  const genericFamilies = Array.from(families.keys()).filter((f) => GENERIC.has(f));
  const namedFamilies = Array.from(families.keys()).filter((f) => !GENERIC.has(f));
  // Family slots: each named font is one slot; generic stacks collapse by
  // category (sans / serif / mono), so system-ui + ui-monospace = 2 slots.
  const GENERIC_CATEGORY = (f) => {
    if (['monospace', 'ui-monospace'].includes(f)) return 'mono';
    if (['serif', 'ui-serif', 'fangsong'].includes(f)) return 'serif';
    return 'sans';
  };
  const genericSlots = new Set(genericFamilies.map(GENERIC_CATEGORY)).size;
  const familySlots = namedFamilies.length + genericSlots;

  // --- Type scale: computed sizes against the --text-* tokens ---
  const typeScale = [];
  for (const name of ['--text-xs', '--text-sm', '--text-base', '--text-lg', '--text-xl', '--text-2xl', '--text-3xl', '--text-4xl', '--text-h1', '--text-h2', '--text-h3', '--text-h4', '--text-h5', '--text-h6']) {
    const px = tokenPx(name);
    if (px) typeScale.push(px);
  }
  const offScaleSizes = [];
  if (typeScale.length) {
    for (const el of textEls) {
      if (['SMALL', 'SUB', 'SUP', 'CODE', 'KBD', 'SAMP'].includes(el.tagName)) continue;
      const fs = parseFloat(getComputedStyle(el).fontSize);
      if (!Number.isFinite(fs) || fs <= 0) continue;
      const nearest = Math.min(...typeScale.map((t) => Math.abs(t - fs)));
      if (nearest > 1 && true) {
        offScaleSizes.push({ element: label(el), fontPx: Math.round(fs * 10) / 10, rect: BOX(el) });
      }
    }
  }

  // --- Spacing: off the 4px grid (project token scale overrides via data attr) ---
  const spacingGrid = parseFloat(rootEl.getAttribute('data-web-audit-spacing-grid') || '4') || 4;
  const offScaleSpacing = [];
  for (const el of all) {
    const cs = getComputedStyle(el);
    // The spacing scale governs layout spacing; inline typographic chips
    // (code, kbd, small, sub/sup) use em-based micro padding by design.
    if (cs.display === 'inline' || ['CODE', 'KBD', 'SAMP', 'SMALL', 'SUB', 'SUP'].includes(el.tagName)) continue;
    const props = [['marginTop', cs.marginTop], ['marginBottom', cs.marginBottom], ['marginLeft', cs.marginLeft], ['marginRight', cs.marginRight], ['paddingTop', cs.paddingTop], ['paddingBottom', cs.paddingBottom], ['paddingLeft', cs.paddingLeft], ['paddingRight', cs.paddingRight], ['rowGap', cs.rowGap], ['columnGap', cs.columnGap]];
    for (const [prop, raw] of props) {
      const v = parseFloat(raw);
      if (!Number.isFinite(v) || v <= 0) continue;
      const nearest = Math.round(v / spacingGrid) * spacingGrid;
      if (Math.abs(v - nearest) > 1 && true) {
        offScaleSpacing.push({ element: label(el), prop, valuePx: Math.round(v), rect: BOX(el) });
      }
    }
  }

  // --- CSSOM: hover / focus-visible coverage and cursor declarations ---
  const hoverSelectors = [];
  const focusSelectors = [];
  const pointerSelectors = [];
  const outlineRemoved = [];
  const collectRules = (rules) => {
    for (const rule of Array.from(rules || [])) {
      if (rule.cssRules) collectRules(rule.cssRules);
      if (!rule.selectorText) continue;
      const sel = rule.selectorText;
      if (sel.includes(':hover')) hoverSelectors.push(sel);
      if (sel.includes(':focus')) focusSelectors.push(sel);
      for (const part of sel.split(',')) {
        const clean = part.replace(/:(hover|focus-visible|focus|active|visited|target)\b/g, '').trim();
        if (!clean) continue;
        try {
          if (rule.style && rule.style.cursor === 'pointer' && document.querySelector(clean)) pointerSelectors.push(clean);
        } catch (e) { /* unsupported selector: skip */ }
      }
      if (rule.style && (rule.style.outlineStyle === 'none' || rule.style.outlineWidth === '0px') && !sel.includes(':focus')) {
        outlineRemoved.push({ selector: sel.slice(0, 120) });
      }
    }
  };
  try {
    for (const sheet of Array.from(document.styleSheets)) {
      try { collectRules(sheet.cssRules); } catch (e) { /* cross-origin sheet: skip */ }
    }
  } catch (e) { /* CSSOM unavailable: hover checks degrade to cursor-only */ }

  const matchesAny = (el, selectors) => selectors.some((sel) => {
    try { return el.matches(sel); } catch (e) { return false; }
  });

  // --- Clickables: cursor, hover, focus coverage, tap size ---
  const clickablesNoCursor = [];
  const clickablesNoHover = [];
  const clickablesNoFocus = [];
  const smallTargets = [];
  const clickableSel = 'a[href], button, input[type="button"], input[type="submit"], input[type="reset"], select, summary, [role="button"], label[for]';
  for (const el of document.querySelectorAll(clickableSel)) {
    if (!visible(el) || el.disabled) continue;
    const cs = getComputedStyle(el);
    const r = el.getBoundingClientRect();
    if (cs.cursor !== 'pointer' && !matchesAny(el, pointerSelectors) && true) {
      clickablesNoCursor.push({ element: label(el), cursor: cs.cursor, rect: BOX(el) });
    }
    const isLabel = el.tagName === 'LABEL';
    const cleanHover = hoverSelectors.map((s) => { const c = s.replace(/:(hover)\b/g, '').trim(); return c || '*'; });
    if (!isLabel && !matchesAny(el, cleanHover) && true) {
      clickablesNoHover.push({ element: label(el), rect: BOX(el) });
    }
    const cleanFocus = focusSelectors.map((s) => { const c = s.replace(/:(focus-visible|focus)\b/g, '').trim(); return c || '*'; });
    if (!isLabel && !matchesAny(el, cleanFocus) && true) {
      clickablesNoFocus.push({ element: label(el), rect: BOX(el) });
    }
    // Tap targets: labels (their control is the target) and checkbox/radio
    // inputs (the wrapping/for label is the target) and inline prose links
    // (WCAG inline-link exception) are not measured on their own box.
    const inputType = (el.getAttribute('type') || '').toLowerCase();
    const inProse = el.closest && el.closest('p, h1, h2, h3, h4, h5, h6');
    if (!isLabel && inputType !== 'checkbox' && inputType !== 'radio' && !inProse && r.width > 0 && r.height > 0 && (r.width < 44 || r.height < 44)) {
      smallTargets.push({ element: label(el), width: Math.round(r.width), height: Math.round(r.height), below24: r.width < 24 || r.height < 24, rect: BOX(el) });
    }
  }

  // --- Links: underline default (text links outside nav/button contexts) ---
  const linksNoUnderline = [];
  for (const el of document.querySelectorAll('a[href]')) {
    if (!visible(el)) continue;
    const inChrome = el.closest('header, nav, footer, h1, h2, h3, h4, h5, h6, .btn, .button, [class*="nav" i], [class*="menu" i]') ||
      (el.classList && (el.classList.contains('tag') || el.classList.contains('badge')));
    if (inChrome) continue;
    const deco = getComputedStyle(el).textDecorationLine || '';
    if (!deco.includes('underline') && true) {
      linksNoUnderline.push({ element: label(el), rect: BOX(el) });
    }
  }

  // --- Images: issues (alt/dimensions/oversize) vs format (non-WebP) ---
  const images = [];
  const nonWebPImages = [];
  const dpr = window.devicePixelRatio || 1;
  for (const img of document.querySelectorAll('img')) {
    if (!visible(img)) continue;
    const src = img.currentSrc || img.getAttribute('src') || '';
    const ext = (src.split('?')[0].split('.').pop() || '').toLowerCase();
    const r = img.getBoundingClientRect();
    const oversize = img.naturalWidth > 0 && r.width > 0 && img.naturalWidth > r.width * dpr * 1.5 && !img.hasAttribute('srcset');
    const entry = {
      src: src.slice(0, 120), format: ext || 'unknown',
      alt: img.hasAttribute('alt') ? 'present' : 'missing',
      dimensions: (img.hasAttribute('width') && img.hasAttribute('height')) ? 'present' : 'missing',
      naturalWidth: img.naturalWidth || null, displayWidth: Math.round(r.width),
      loading: img.getAttribute('loading') || 'eager(default)',
      oversize: !!oversize, rect: BOX(img),
    };
    if (['png', 'jpg', 'jpeg', 'gif'].includes(ext) && !src.startsWith('data:')) {
      nonWebPImages.push(entry);
    }
    if (!img.hasAttribute('alt') || !img.hasAttribute('width') || !img.hasAttribute('height') || oversize) {
      images.push(entry);
    }
  }

  // --- Icons: PNG/jpg icon images, icon fonts, emoji in controls ---
  const pngIcons = Array.from(document.querySelectorAll('img')).filter((img) => visible(img) && /\.(png|jpe?g|gif)$/i.test((img.getAttribute('src') || '').split('?')[0]) && /(icon|glyph|arrow|star|check|user)/i.test(img.getAttribute('src') || '')).map((img) => ({ src: (img.getAttribute('src') || '').slice(0, 120), rect: BOX(img) }));
  const iconFontEls = all.filter((el) => {
    const cls = (el.className && typeof el.className === 'string') ? el.className : '';
    const ff = getComputedStyle(el).fontFamily || '';
    return /(^|\s)(fa|fas|far|fab|material-icons|icon-font)/.test(cls) || /font ?awesome|material icons/i.test(ff);
  }).map((el) => ({ element: label(el), fontFamily: (getComputedStyle(el).fontFamily || '').slice(0, 80), rect: BOX(el) }));
  const EMOJI = /[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}]/u;
  const emojiControls = Array.from(document.querySelectorAll('button, a[href], [role="button"]')).filter((el) => visible(el) && EMOJI.test(el.innerText || '')).map((el) => ({ element: label(el), rect: BOX(el) }));

  // --- Contrast (approximate; confirm flagged items on the screenshot) ---
  const lowContrast = [];
  for (const el of textEls) {
    // Disabled controls are exempt from contrast requirements.
    if (el.disabled || (el.closest && el.closest('[disabled], [aria-disabled="true"]'))) continue;
    const cs = getComputedStyle(el);
    const fg = parseColor(cs.color);
    const bg = effectiveBg(el);
    if (!fg || !bg) continue;
    const ratio = contrastOf(fg, bg);
    const fs = parseFloat(cs.fontSize) || 0;
    const bold = parseInt(cs.fontWeight, 10) >= 700 || cs.fontWeight === 'bold';
    const large = fs >= 24 || (fs >= 18.66 && bold);
    const bar = large ? 3 : 4.5;
    if (ratio < bar && true) {
      lowContrast.push({ element: label(el), ratio: Math.round(ratio * 100) / 100, bar, fontPx: fs });
    }
  }

  // --- Font resources (third-party font CDN = lead; self-hosted = goal) ---
  const fontResources = (typeof performance !== 'undefined' && performance.getEntriesByType)
    ? performance.getEntriesByType('resource').filter((r) => /\.(woff2?|ttf|otf)(\?|$)/i.test(r.name) || /fonts\.(googleapis|gstatic)\.com/.test(r.name)).slice(0, MAX_SAMPLES).map((r) => ({ url: r.name.slice(0, 140), transferSize: r.transferSize, thirdPartyFontCdn: /fonts\.(googleapis|gstatic)\.com/.test(r.name) }))
    : [];

  // --- Payload budget (tier-1 performance check; Lighthouse confirms) ---
  const resourceKind = (r) => {
    const name = (r.name || '').split('?')[0].toLowerCase();
    if (/\.(woff2?|ttf|otf)$/.test(name) || r.initiatorType === 'font') return 'font';
    if (/\.css$/.test(name) || r.initiatorType === 'css' || r.initiatorType === 'link') return 'css';
    if (/\.m?js$/.test(name) || r.initiatorType === 'script') return 'js';
    if (/\.(avif|webp|png|jpe?g|gif|svg|ico)$/.test(name) || r.initiatorType === 'img') return 'image';
    return 'other';
  };
  const payload = { cssBytes: 0, jsBytes: 0, fontBytes: 0, imageBytes: 0, otherBytes: 0, totalBytes: 0, largest: [], renderBlockingStylesheets: [], blockingScripts: [] };
  if (typeof performance !== 'undefined' && performance.getEntriesByType) {
    const entries = performance.getEntriesByType('resource').map((r) => {
      const kind = resourceKind(r);
      const bytes = r.transferSize > 0 ? r.transferSize : (r.decodedBodySize || 0);
      return { url: r.name.slice(0, 140), kind, bytes };
    });
    for (const e of entries) {
      payload.totalBytes += e.bytes;
      payload[e.kind + 'Bytes'] += e.bytes;
    }
    payload.largest = entries.slice().sort((a, b) => b.bytes - a.bytes).slice(0, 10);
  }
  payload.renderBlockingStylesheets = Array.from(document.querySelectorAll('link[rel="stylesheet"]'))
    .filter((l) => !l.disabled && (l.media || 'all') !== 'print')
    .map((l) => (l.getAttribute('href') || '').slice(0, 140));
  payload.blockingScripts = Array.from(document.scripts)
    .filter((s) => s.src && !s.async && !s.defer && (s.type === '' || s.type === 'text/javascript') && s.closest && s.closest('head'))
    .map((s) => s.src.slice(0, 140));

  const h1s = document.querySelectorAll('h1').length;

  return {
    url: location.href,
    title: document.title,
    generatedAt: new Date().toISOString(),
    userAgent: navigator.userAgent,
    viewport: { width: window.innerWidth, height: window.innerHeight, devicePixelRatio: dpr },
    document: {
      scrollWidth: rootEl.scrollWidth,
      horizontalOverflowPx: Math.max(0, rootEl.scrollWidth - window.innerWidth),
      lang: rootEl.lang || null,
      h1Count: h1s,
    },
    fonts: {
      primaryFamilies: Array.from(families.entries()).map(([family, count]) => ({ family, count })),
      namedFamilies,
      familySlots,
      maxFamilies: MAX_FAMILIES,
      withinFamilyBudget: familySlots <= MAX_FAMILIES,
      weightsUsed: Array.from(weights.entries()).map(([weight, count]) => ({ weight, count })),
      allowedWeights: ALLOWED_WEIGHTS,
      offBudgetWeightSamples: offBudgetWeights.slice(0, MAX_SAMPLES),
      resources: fontResources,
    },
    payload,
    counts: {
      textElements: textEls.length,
      offScaleSizes: offScaleSizes.length,
      offScaleSpacing: offScaleSpacing.length,
      clickablesNoCursor: clickablesNoCursor.length,
      clickablesNoHover: clickablesNoHover.length,
      clickablesNoFocus: clickablesNoFocus.length,
      smallTargets: smallTargets.length,
      linksNoUnderline: linksNoUnderline.length,
      imageIssues: images.length,
      nonWebPImages: nonWebPImages.length,
      pngIcons: pngIcons.length,
      iconFontEls: iconFontEls.length,
      emojiControls: emojiControls.length,
      lowContrast: lowContrast.length,
      outlineRemovedRules: outlineRemoved.length,
    },
    samples: {
      offScaleSizes: offScaleSizes.slice(0, MAX_SAMPLES),
      offScaleSpacing: offScaleSpacing.slice(0, MAX_SAMPLES),
      clickablesNoCursor: clickablesNoCursor.slice(0, MAX_SAMPLES),
      clickablesNoHover: clickablesNoHover.slice(0, MAX_SAMPLES),
      clickablesNoFocus: clickablesNoFocus.slice(0, MAX_SAMPLES),
      smallTargets: smallTargets.slice(0, MAX_SAMPLES),
      linksNoUnderline: linksNoUnderline.slice(0, MAX_SAMPLES),
      images: images.slice(0, MAX_SAMPLES),
      nonWebPImages: nonWebPImages.slice(0, MAX_SAMPLES),
      pngIcons: pngIcons.slice(0, MAX_SAMPLES),
      iconFontEls: iconFontEls.slice(0, MAX_SAMPLES),
      emojiControls: emojiControls.slice(0, MAX_SAMPLES),
      lowContrast: lowContrast.slice(0, MAX_SAMPLES),
      outlineRemoved: outlineRemoved.slice(0, MAX_SAMPLES),
    },
    notes: [
      'Counts are true totals; samples are capped. Hover/focus coverage is read from CSSOM; cross-origin stylesheets are skipped and reported coverage is a lead, not proof — confirm on the screenshot.',
      'Zero-transfer resources are leads (cached/cross-origin report 0); payload bytes fall back to decoded size when transfer size is 0 — confirm claims via the driver network log or Lighthouse.',
      'Non-WebP images are reported separately from image issues; a small legitimate PNG (e.g. from a design) appears for review, not automatic failure.',
    ],
  };
})()
