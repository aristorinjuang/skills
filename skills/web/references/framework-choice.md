# Framework choice — Vanilla, Angular, React, Vue

Load this reference when a project needs a front-end stack decision. Suggest from the use case, then follow the user's preference (familiarity is a legitimate reason — the point is that the suggestion was made on the merits).

## Always TypeScript

- New work: **TypeScript always** — Vanilla, React, Vue, Angular alike. TypeScript programmers can work with JavaScript; the reverse is not true, and the tooling (editor, tests, refactoring) pays for itself immediately.
- Angular enforces it (TypeScript by default). React needs it added (Vite template / `tsc`). Vue takes `lang="ts"` out of the box (`<script setup lang="ts">`).
- Legacy projects written in JavaScript (with or without jQuery): adapt to the codebase — write JavaScript in their idiom, do not rewrite a working legacy front-end to TypeScript as a drive-by. Offer incremental adoption (checkJs, JSDoc types, per-file migration) instead.
- **Project contract exception:** some surfaces ship plain JavaScript *by contract* — CMS theme scripts served verbatim with no build step, for example. There, plain JS matching the contract (and its DOM contract with the templates) is correct; TypeScript would need a build the contract forbids. Follow the contract, and say so.

## Decision tree

```
Is there a real client-side app (state, routing, frequent updates)?
├─ No — content site, CMS theme, landing pages, docs
│    → Vanilla + TypeScript (or the CMS's own .gohtml/ERB/Jinja templates).
│      The lightest correct answer; base.css + app.css carry the design.
└─ Yes
   ├─ Team wants enforced TypeScript + architecture passing as default
   │  (separate templates from logic, built-in forms/routing/DI/testing)
   │    → Angular. SSR/SSG built in, best testing story.
   ├─ Largest ecosystem / hiring pool / component library you need
   │    → React (+ the meta-framework the project needs: Next.js,
   │      Remix/React Router, or Vite SPA). SSR comes from the framework.
   └─ Light front-end inside a backend-rendered app (Laravel Inertia,
      Go templates, Rails + a sprinkle), minimal ceremony
       → Vue 3. Nuxt/Quasar when SSR/SSG is needed later.
```

## Notes per option

- **Vanilla TS**: first-class, not a fallback. Progressive enhancement, no framework tax, works inside server-rendered shells and CMS themes. Use web components or small modules before reaching for a framework.
- **Angular**: CLI-first (install Angular CLI before scaffolding), `npm create` style flows do not apply. Deployment of SSR needs hosting config the SPA does not — check the target host (e.g. Amplify needs `amplify.yml` for Angular/Vue, React/Next often deploys without one).
- **React**: you choose the toolchain (Vite, Next.js, …). Testing needs Jest/Vitest + Testing Library; E2E via Playwright. Largest community — if the user already knows React, that is the answer.
- **Vue**: single-file components, gentle learning curve, excellent with backend-rendered pages. Works CDN-only for prototypes; build with Vite for real apps. The admin-panel pattern in many Go/Rails shops (Vue SPA + JSON API) is this shape.
- **jQuery**: dead for new work. Legacy jQuery stays until the touched module is rewritten; never add new jQuery plugins.

## Tests

Whichever stack: unit-test functions test-first (Vitest/Jest, Vue Test Utils / Testing Library / Angular TestBed), E2E the critical journeys (Playwright), and UI-test every visible change (`ui-tests.md`). A framework's test story is a selection criterion, not an afterthought — Angular's is the most batteries-included; React/Vue assemble theirs.
