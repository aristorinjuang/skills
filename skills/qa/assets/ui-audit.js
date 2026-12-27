/*
 * ui-audit.js — measurable UI audit for the qa skill.
 *
 * Usage (Playwright / Chrome eval): paste this whole file as the evaluated
 * expression, e.g.
 *   playwright-cli --raw eval "$(cat assets/ui-audit.js)"
 * or page.evaluate(<file contents>). It is an IIFE returning a JSON-safe
 * object: overflow, spacing scale, tap targets, text size/clipping/overlap,
 * approximate contrast, and accessibility basics. Threshold defaults mirror
 * references/ui-review.md §1; tune them in the test-cases Conventions, not here.
 */
(() => {
  const MAX_SAMPLES = 25;
  const BOX = (el) => {
    const r = el.getBoundingClientRect();
    return {
      x: Math.round(r.x), y: Math.round(r.y),
      width: Math.round(r.width), height: Math.round(r.height),
    };
  };
  const visible = (el) => {
    const r = el.getBoundingClientRect();
    if (r.width === 0 || r.height === 0) return false;
    const cs = getComputedStyle(el);
    return cs.display !== 'none' && cs.visibility !== 'hidden' && Number(cs.opacity) > 0;
  };
  const label = (el) => {
    const cls = (el.className && typeof el.className === 'string') ? '.' + el.className.trim().split(/\s+/).join('.') : '';
    // Never copy text out of form fields or marked-secret regions into evidence.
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
  const contrast = (fg, bg) => {
    const l1 = luminance(fg), l2 = luminance(bg);
    return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05);
  };
  const effectiveBg = (el) => {
    let node = el;
    while (node && node !== document.documentElement) {
      const c = parseColor(getComputedStyle(node).backgroundColor);
      if (c && c.a >= 1) return c;
      if (c && c.a === 0) { node = node.parentElement; continue; }
      if (c) return null; // translucent over unknown backdrop
      node = node.parentElement;
    }
    const b = parseColor(getComputedStyle(document.documentElement).backgroundColor);
    return b && b.a >= 1 ? b : { r: 255, g: 255, b: 255, a: 1 };
  };

  const all = Array.from(document.querySelectorAll('body *')).filter(visible);
  const textEls = all.filter((el) => {
    return Array.from(el.childNodes).some((n) => n.nodeType === 3 && n.textContent.trim().length > 0);
  });

  // Spacing scale: values off the 4px grid (2px tolerance), most frequent first.
  const spacingFreq = new Map();
  const offScaleSamples = [];
  for (const el of all) {
    const cs = getComputedStyle(el);
    const vals = [
      ['marginTop', cs.marginTop], ['marginBottom', cs.marginBottom],
      ['marginLeft', cs.marginLeft], ['marginRight', cs.marginRight],
      ['paddingTop', cs.paddingTop], ['paddingBottom', cs.paddingBottom],
      ['paddingLeft', cs.paddingLeft], ['paddingRight', cs.paddingRight],
      ['rowGap', cs.rowGap], ['columnGap', cs.columnGap],
    ];
    for (const [prop, raw] of vals) {
      const v = parseFloat(raw);
      if (!Number.isFinite(v) || v <= 0) continue;
      const nearest = Math.round(v / 4) * 4;
      if (Math.abs(v - nearest) > 2) {
        spacingFreq.set(Math.round(v), (spacingFreq.get(Math.round(v)) || 0) + 1);
        if (offScaleSamples.length < MAX_SAMPLES) {
          offScaleSamples.push({ element: label(el), prop, value: Math.round(v), rect: BOX(el) });
        }
      }
    }
  }
  const offScaleValues = Array.from(spacingFreq.entries())
    .sort((a, b) => b[1] - a[1]).slice(0, 10)
    .map(([value, count]) => ({ value, count }));

  // Tap targets: primary interactive elements under 44px.
  const smallTargets = [];
  const targetSel = 'a[href], button, input, select, textarea, summary, [role="button"], [tabindex]';
  for (const el of document.querySelectorAll(targetSel)) {
    if (!visible(el) || el.disabled) continue;
    const r = el.getBoundingClientRect();
    if (r.width > 0 && r.height > 0 && (r.width < 44 || r.height < 44)) {
      smallTargets.push({
        element: label(el), width: Math.round(r.width), height: Math.round(r.height),
        below24: r.width < 24 || r.height < 24, rect: BOX(el),
      });
      if (smallTargets.length >= MAX_SAMPLES) break;
    }
  }

  // Tiny text and clipped text.
  const tinyText = [];
  const clippedText = [];
  for (const el of textEls) {
    const cs = getComputedStyle(el);
    const fs = parseFloat(cs.fontSize);
    if (Number.isFinite(fs) && fs > 0 && fs < 12 && tinyText.length < MAX_SAMPLES) {
      tinyText.push({ element: label(el), fontPx: fs, rect: BOX(el) });
    }
    if ((cs.overflow === 'hidden' || cs.overflowY === 'hidden') &&
        el.scrollHeight > el.clientHeight + 2 && el.clientHeight > 0 &&
        clippedText.length < MAX_SAMPLES) {
      clippedText.push({
        element: label(el), clientHeight: el.clientHeight, scrollHeight: el.scrollHeight, rect: BOX(el),
      });
    }
  }

  // Overlapping visible leaf-text blocks (sampled; ancestor pairs excluded).
  // The pairwise scan is capped at ~800 blocks (evenly stride-sampled) so huge
  // pages stay fast; `overlapCandidates`/`overlapSampled` in counts say so.
  const overlaps = [];
  const leafText = textEls.filter((el) => el.children.length === 0);
  const overlapStep = Math.max(1, Math.ceil(leafText.length / 800));
  const sampledText = overlapStep === 1 ? leafText : leafText.filter((_, idx) => idx % overlapStep === 0);
  const rects = sampledText.map((el) => ({ el, r: el.getBoundingClientRect() }));
  outer:
  for (let i = 0; i < rects.length; i++) {
    for (let j = i + 1; j < rects.length; j++) {
      const a = rects[i], b = rects[j];
      if (a.el.contains(b.el) || b.el.contains(a.el)) continue;
      const ix = Math.min(a.r.right, b.r.right) - Math.max(a.r.left, b.r.left);
      const iy = Math.min(a.r.bottom, b.r.bottom) - Math.max(a.r.top, b.r.top);
      if (ix > 2 && iy > 2) {
        overlaps.push({ a: label(a.el), b: label(b.el), overlapPx: [Math.round(ix), Math.round(iy)] });
        if (overlaps.length >= MAX_SAMPLES) break outer;
      }
    }
  }

  // Approximate contrast for text elements.
  const lowContrast = [];
  for (const el of textEls) {
    const cs = getComputedStyle(el);
    const fg = parseColor(cs.color);
    const bg = effectiveBg(el);
    if (!fg || !bg) continue;
    const ratio = contrast(fg, bg);
    const fs = parseFloat(cs.fontSize) || 0;
    const bold = parseInt(cs.fontWeight, 10) >= 700 || cs.fontWeight === 'bold';
    const large = fs >= 24 || (fs >= 18.66 && bold);
    const bar = large ? 3 : 4.5;
    if (ratio < bar && lowContrast.length < MAX_SAMPLES) {
      lowContrast.push({ element: label(el), ratio: Math.round(ratio * 100) / 100, bar, fontPx: fs });
    }
  }

  // Accessibility basics.
  const imagesMissingAlt = Array.from(document.querySelectorAll('img'))
    .filter((img) => visible(img) && !img.hasAttribute('alt'))
    .slice(0, MAX_SAMPLES).map((img) => ({ src: (img.getAttribute('src') || '').slice(0, 80), rect: BOX(img) }));
  const controlsMissingName = [];
  for (const el of document.querySelectorAll('button, a[href], input, select, textarea, [role="button"]')) {
    if (!visible(el)) continue;
    const name = (el.getAttribute('aria-label') || el.innerText || el.value || el.placeholder || '').trim();
    if (!name && controlsMissingName.length < MAX_SAMPLES) {
      controlsMissingName.push({ element: label(el), rect: BOX(el) });
    }
  }
  const h1s = document.querySelectorAll('h1').length;

  // Zero-transfer resources are only LEADS (cached/cross-origin often report 0):
  // confirm via the driver network log before claiming a failed request.
  const suspectResources = (typeof performance !== 'undefined' && performance.getEntriesByType)
    ? performance.getEntriesByType('resource')
        .filter((r) => r.transferSize === 0 && r.duration > 0 && !r.name.startsWith('data:'))
        .slice(0, MAX_SAMPLES).map((r) => r.name.slice(0, 120))
    : [];

  return {
    url: location.href,
    title: document.title,
    generatedAt: new Date().toISOString(),
    userAgent: navigator.userAgent,
    viewport: { width: window.innerWidth, height: window.innerHeight, devicePixelRatio: window.devicePixelRatio },
    document: {
      scrollWidth: document.documentElement.scrollWidth,
      scrollHeight: document.documentElement.scrollHeight,
      horizontalOverflowPx: Math.max(0, document.documentElement.scrollWidth - window.innerWidth),
      lang: document.documentElement.lang || null,
      h1Count: h1s,
    },
    counts: {
      visibleElements: all.length,
      textElements: textEls.length,
      offScaleSpacingValues: spacingFreq.size,
      smallTargets: smallTargets.length,
      tinyText: tinyText.length,
      clippedText: clippedText.length,
      overlappingPairs: overlaps.length,
      overlapCandidates: leafText.length,
      overlapSampled: rects.length,
      lowContrast: lowContrast.length,
      imagesMissingAlt: imagesMissingAlt.length,
      controlsMissingName: controlsMissingName.length,
    },
    offScaleValues,
    offScaleSamples,
    smallTargets,
    tinyText,
    clippedText,
    overlaps,
    lowContrast,
    imagesMissingAlt,
    controlsMissingName,
    suspectResources,
  };
})()
