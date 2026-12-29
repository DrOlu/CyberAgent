#!/usr/bin/env bash
# rebrand.sh — Apply CyberAgent rebrand after merging upstream (multica-ai/multica).
#
# POLICY (very important):
#   FUNCTIONAL URLs stay as upstream Multica URLs. Examples:
#     - api.multica.ai, multica.ai, www.multica.ai (CLI server endpoints, web app)
#     - github.com/multica-ai/multica (Go import paths, GH issue references)
#     - multica-ai/tap/multica (Homebrew tap)
#     - test fixture emails @multica.ai
#     - environment variables: MULTICA_*
#     - upstream package scopes: @multica/*
#     - binary name: multica
#
#   ONLY upgrade-path / publishing endpoints point to DrOlu/CyberAgent:
#     - GitHub Releases API (FetchLatestRelease) — handled directly in
#       server/internal/cli/update.go via snapshot, NOT via sed here.
#     - Docker images we publish (ghcr.io/drolu/cyberagent-*) — handled in
#       docker-compose.selfhost.yml via snapshot.
#
#   USER-VISIBLE BRAND NAME: "Multica" → "CyberAgent" in display strings only.
#     We carefully scope this so it never touches functional URLs, code
#     identifiers, or import paths. Any pattern below that includes a "."
#     MUST escape it (\.) to avoid matching "multica-ai".
#
# Two phases:
#   1. RESTORE: Copy back CyberAgent-owned files from .cyberagent-snapshot/
#   2. REBRAND: Run sed substitutions to replace user-visible "Multica" strings
#      with "CyberAgent" equivalents.
#
# Usage:
#   ./scripts/rebrand.sh              # run both phases
#   ./scripts/rebrand.sh --restore    # restore only
#   ./scripts/rebrand.sh --rebrand    # rebrand substitutions only
#
set -uo pipefail
cd "$(git rev-parse --show-toplevel)"

PHASE="${1:-all}"

# ── Helper: in-place sed (GNU sed on CI, tolerates missing files) ──────────
_sed() {
  local file="$1" expr="$2"
  [ -f "$file" ] || return 0
  sed -i "$expr" "$file" 2>/dev/null || true
}

# ── Phase 1: Restore CyberAgent-owned files ──────────────────────────────────
restore_files() {
  local snap=".cyberagent-snapshot"
  if [ ! -d "$snap" ]; then
    echo "::warning::No snapshot directory ($snap) — skipping restore"
    return 0
  fi

  echo "Restoring CyberAgent-specific files from snapshot..."
  rsync -a --no-implied-dirs "$snap/" ./ || [ $? -eq 24 ]
  echo "Restore complete."
}

# ── Phase 2: Sed-based rebrand substitutions ─────────────────────────────────
rebrand_substitutions() {
  echo "Applying CyberAgent rebrand substitutions..."

  # ── Workflow fixes (CI Postgres credentials are functional but local) ──
  _sed .github/workflows/ci.yml 's/POSTGRES_DB: multica/POSTGRES_DB: cyberagent/g'
  _sed .github/workflows/ci.yml 's/POSTGRES_USER: multica/POSTGRES_USER: cyberagent/g'
  _sed .github/workflows/ci.yml 's/POSTGRES_PASSWORD: multica/POSTGRES_PASSWORD: cyberagent/g'
  _sed .github/workflows/ci.yml 's/pg_isready -U multica -d multica/pg_isready -U cyberagent -d cyberagent/g'
  _sed .github/workflows/ci.yml 's|postgres://multica:multica@|postgres://cyberagent:cyberagent@|g'

  # release.yml — Owner guard, Docker image names, Homebrew removal
  # These are upgrade-path / publishing endpoints under DrOlu org.
  _sed .github/workflows/release.yml "s/github.repository_owner == 'multica-ai'/github.repository_owner == 'DrOlu'/g"
  _sed .github/workflows/release.yml 's|ghcr.io/${{ github.repository_owner }}/multica-backend|ghcr.io/drolu/cyberagent-backend|g'
  _sed .github/workflows/release.yml 's|ghcr.io/${{ github.repository_owner }}/multica-web|ghcr.io/drolu/cyberagent-web|g'
  _sed .github/workflows/release.yml 's/Multica Backend/CyberAgent Backend/g'
  _sed .github/workflows/release.yml 's/Multica self-hosted backend/CyberAgent self-hosted backend/g'
  _sed .github/workflows/release.yml 's/Multica Web/CyberAgent Web/g'
  _sed .github/workflows/release.yml 's/Multica self-hosted web frontend/CyberAgent self-hosted web frontend/g'
  _sed .github/workflows/release.yml '/HOMEBREW_TAP_GITHUB_TOKEN/d'

  # ── GoReleaser ──────────────────────────────────────────────────────────
  _sed .goreleaser.yml 's/^project_name: multica$/project_name: cyberagent/'
  if grep -q '^brews:' .goreleaser.yml 2>/dev/null; then
    python3 -c "
import re
text = open('.goreleaser.yml').read()
text = re.sub(r'\nbrews:.*', '', text, flags=re.DOTALL)
text = text.rstrip() + '\n'
open('.goreleaser.yml', 'w').write(text)
"
  fi

  # ── Desktop config ─────────────────────────────────────────────────────
  _sed apps/desktop/electron-builder.yml 's/appId:.*com.multica/appId: ng.hyperspace.cyberagent/g'
  _sed apps/desktop/electron-builder.yml 's|productName: Multica|productName: CyberAgent|g'
  _sed apps/desktop/electron-builder.yml 's|protocol: multica|protocol: cyberagent|g'
  _sed apps/desktop/package.json 's/"name": "Multica"/"name": "CyberAgent"/g'
  _sed apps/desktop/package.json 's/"productId":.*"com.multica"/"productId": "ng.hyperspace.cyberagent"/g'

  # ── Desktop main process ───────────────────────────────────────────────
  # apps/desktop/src/main/index.ts is NOT snapshot-restored (removed from
  # rebrand-manifest.txt 2026-11-27): while it was manifest-frozen, every
  # sync shipped a months-old main process against a current preload. The
  # preload's sync IPC (window:other-workspaces / window:focus-workspace /
  # dev-toolbar get) deadlocked the renderer forever — no main handler ever
  # answered — which is the v1.5.372 settings-tab freeze. These targeted
  # substitutions are the only fork deltas the file needs; everything else
  # tracks upstream so future merges stay clean.
  _sed apps/desktop/src/main/index.ts 's/const PROTOCOL = "multica";/const PROTOCOL = "cyberagent";/g'
  _sed apps/desktop/src/main/index.ts 's/Multica Canary/CyberAgent Canary/g'
  _sed apps/desktop/src/main/index.ts 's/app.setName("Multica");/app.setName("CyberAgent");/g'
  _sed apps/desktop/src/main/index.ts 's/is.dev ? "ai.multica.desktop.dev" : "ai.multica.desktop",/is.dev ? "ng.hyperspace.cyberagent.dev" : "ng.hyperspace.cyberagent",/g'

  # index.test.ts tracks upstream like index.ts; mirror the index.ts app-name
  # deltas in the single-instance test expectations (setName / setPath
  # strings assert the rebranded app name and Canary dev title).
  _sed apps/desktop/src/main/index.test.ts 's/setName:Multica Canary/setName:CyberAgent Canary/g'
  _sed apps/desktop/src/main/index.test.ts 's|/fake/appData/Multica Canary|/fake/appData/CyberAgent Canary|g'
  _sed apps/desktop/src/main/index.test.ts 's/setName:Multica/setName:CyberAgent/g'

  # ── package.json (root) ─────────────────────────────────────────────────
  _sed package.json 's/"name": "multica"/"name": "cyberagent"/g'

  # ── Docker compose — only the self-hosted file points to our published
  #    images (drolu/cyberagent-*). Everything else is left alone.
  _sed docker-compose.selfhost.yml 's|ghcr.io/multica-ai/multica-backend|ghcr.io/drolu/cyberagent-backend|g'
  _sed docker-compose.selfhost.yml 's|ghcr.io/multica-ai/multica-web|ghcr.io/drolu/cyberagent-web|g'

  # ── LICENSE author ─────────────────────────────────────────────────────
  _sed LICENSE 's/Copyright.*Multica/Copyright Hyperspace Technologies/g' || true

  # ── Docs and Markdown — broad user-visible replacements ─────────────────
  # NOTE: NO multica.ai → cyberagent.sh substitution here. Functional URLs
  # in docs (api.multica.ai, multica.ai) stay as-is. Only the brand name
  # itself is rewritten in display contexts.
  find . -type f '(' -name '*.md' -o -name '*.mdx' ')' \
    ! -path './.git/*' ! -path './node_modules/*' ! -path './.cyberagent-snapshot/*' \
    -exec sed -i \
      -e 's/Multica AI/CyberAgent/g' \
      -e 's/Multica CLI/CyberAgent CLI/g' \
      -e 's/Multica platform/CyberAgent platform/g' \
      -e 's/Multica Cloud/CyberAgent Cloud/g' \
      -e 's/Multica Self-Hosted/CyberAgent Self-Hosted/g' \
      -e 's/Multica Docs/CyberAgent Docs/g' \
      -e 's/Multica Desktop/CyberAgent Desktop/g' \
      -e 's/The Multica/The CyberAgent/g' \
      -e 's/the Multica/the CyberAgent/g' \
      -e 's/in Multica/in CyberAgent/g' \
      -e 's/to Multica/to CyberAgent/g' \
      -e 's/for Multica/for CyberAgent/g' \
      -e 's/on Multica/on CyberAgent/g' \
      -e 's/of Multica/of CyberAgent/g' \
      -e 's/with Multica/with CyberAgent/g' \
      -e 's/from Multica/from CyberAgent/g' \
      -e 's/by Multica/by CyberAgent/g' \
      -e 's/your Multica/your CyberAgent/g' \
      -e 's/using Multica/using CyberAgent/g' \
      -e 's/A Multica/A CyberAgent/g' \
      {} + 2>/dev/null || true

  # ── Locales / i18n JSON — brand-name only, no URL substitution ──────────
  find packages/views/locales -type f -name '*.json' \
    -exec sed -i \
      -e 's/"Multica"/"CyberAgent"/g' \
      -e 's/Multica AI/CyberAgent/g' \
      -e 's/Multica Cloud/CyberAgent Cloud/g' \
      -e 's/Multica Desktop/CyberAgent Desktop/g' \
      -e 's/Multica Projects/CyberAgent Projects/g' \
      -e 's/Multica Self-Hosted/CyberAgent Self-Hosted/g' \
      -e 's/Multica Projects/CyberAgent Projects/g' \
      -e 's/the Multica/the CyberAgent/g' \
      -e 's/The Multica/The CyberAgent/g' \
      -e 's/in Multica/in CyberAgent/g' \
      -e 's/from Multica/from CyberAgent/g' \
      -e 's/with Multica/with CyberAgent/g' \
      -e 's/to Multica/to CyberAgent/g' \
      -e 's/of Multica/of CyberAgent/g' \
      -e 's/by Multica/by CyberAgent/g' \
      -e 's/on Multica/on CyberAgent/g' \
      -e 's/for Multica/for CyberAgent/g' \
      -e 's/your Multica/your CyberAgent/g' \
      -e 's/when Multica/when CyberAgent/g' \
      -e 's/uses Multica/uses CyberAgent/g' \
      -e 's/run Multica/run CyberAgent/g' \
      -e 's/access Multica/access CyberAgent/g' \
      -e 's/Opening Multica/Opening CyberAgent/g' \
      -e 's/"Multica is working/"CyberAgent is working/g' \
      -e 's/"Ask Multica agent"/"Ask CyberAgent agent"/g' \
      -e 's/"Ask Multica"/"Ask CyberAgent"/g' \
      -e 's/Let Multica know/Let CyberAgent know/g' \
      -e 's/Multica knows/CyberAgent knows/g' \
      -e 's/Multica drives/CyberAgent drives/g' \
      -e 's/Welcome to Multica/Welcome to CyberAgent/g' \
      -e 's/about Multica/about CyberAgent/g' \
      -e 's/use Multica/use CyberAgent/g' \
      -e 's/Install the Multica CLI/Install the CyberAgent CLI/g' \
      -e 's/Multica will generate/CyberAgent will generate/g' \
      -e 's/inside Multica/inside CyberAgent/g' \
      -e 's/connect to Multica/connect to CyberAgent/g' \
      -e 's/Multica CLI/CyberAgent CLI/g' \
      -e 's/Multica Helper/CyberAgent Helper/g' \
      {} + 2>/dev/null || true

  # zh-Hans locales: standalone "Multica" word in Chinese text — safe to
  # blanket-replace because there are no English code identifiers nearby.
  find packages/views/locales/zh-Hans -type f -name '*.json' \
    -exec sed -i 's/Multica/CyberAgent/g' {} + 2>/dev/null || true

  # ── Onboarding starter content (TS files with template literals that
  #    render directly into user-visible issue descriptions). These hold
  #    the "Welcome to Multica" / "Agents in Multica are triggered..." etc.
  #    strings that ship as the first-run guided issues. Brand name only;
  #    URLs (https://multica.ai/docs/...) remain functional.
  find packages/views/onboarding -type f -name '*.ts' \
    ! -path '*/node_modules/*' \
    -exec sed -i \
      -e 's/Welcome to Multica/Welcome to CyberAgent/g' \
      -e 's/about Multica/about CyberAgent/g' \
      -e 's/use Multica/use CyberAgent/g' \
      -e 's/in Multica/in CyberAgent/g' \
      -e 's/inside Multica/inside CyberAgent/g' \
      -e 's/from Multica/from CyberAgent/g' \
      -e 's/using Multica/using CyberAgent/g' \
      -e 's/with Multica/with CyberAgent/g' \
      -e 's/connect to Multica/connect to CyberAgent/g' \
      -e 's/Multica works best/CyberAgent works best/g' \
      -e 's/How Multica triggers/How CyberAgent triggers/g' \
      -e 's/Agents in Multica/Agents in CyberAgent/g' \
      -e 's/Multica! 👋/CyberAgent! 👋/g' \
      -e 's/Multica — let/CyberAgent — let/g' \
      -e 's/欢迎来到 Multica/欢迎来到 CyberAgent/g' \
      -e 's/Multica 里/CyberAgent 里/g' \
      -e 's/Multica 的/CyberAgent 的/g' \
      -e 's/Multica 中/CyberAgent 中/g' \
      -e 's/用 Multica/用 CyberAgent/g' \
      -e 's/在 Multica/在 CyberAgent/g' \
      -e 's/Multica 能/CyberAgent 能/g' \
      -e 's/Multica。/CyberAgent。/g' \
      -e 's/Multica ——/CyberAgent ——/g' \
      {} + 2>/dev/null || true

  # ── Test files in packages/views that assert on rebranded i18n strings ──
  # The locale JSON sed pass above rewrites user-visible copy
  # ("Welcome to Multica" → "Welcome to CyberAgent" etc.). Tests rendered
  # through React Testing Library look up that same copy via getByText,
  # so the brand-name expectations in test regexes must follow. We restrict
  # the substitutions to the same narrow set used for JSON locales above —
  # NOT a blanket 'Multica' rewrite — so identifiers like the
  # "Multica Helper" agent-name constant (defined in
  # packages/views/workspace/welcome-after-onboarding.tsx and asserted as a
  # literal string) stay intact.
  find packages/views -type f '(' -name '*.test.ts' -o -name '*.test.tsx' ')' \
    ! -path '*/node_modules/*' \
    -exec sed -i \
      -e 's|Ask Multica agent|Ask CyberAgent agent|g' \
      -e 's|Ask Multica|Ask CyberAgent|g' \
      -e 's|Welcome to Multica|Welcome to CyberAgent|g' \
      -e 's|welcome to Multica|welcome to CyberAgent|g' \
      -e 's|use Multica|use CyberAgent|g' \
      -e 's|hear about Multica|hear about CyberAgent|g' \
      -e 's|Go to Multica|Go to CyberAgent|g' \
      -e 's|by Multica|by CyberAgent|g' \
      -e 's|by multica|by cyberagent|g' \
      -e 's|Multica Desktop|CyberAgent Desktop|g' \
      -e 's|Multica Projects|CyberAgent Projects|g' \
      -e 's|sign in to multica|sign in to CyberAgent|g' \
      -e 's|access Multica|access CyberAgent|g' \
      {} + 2>/dev/null || true

  # Help launcher docs href: the component is snapshotted to cyberagent.ng/docs.html
  # (no locale suffixes). Upstream tests assert locale-aware multica.ai/docs URLs;
  # rewrite those expectations after every merge. Longer paths first so /docs/zh
  # does not become cyberagent.ng/docs.html/zh.
  _sed packages/views/layout/help-launcher.test.tsx 's|https://multica.ai/docs/zh|https://cyberagent.ng/docs.html|g'
  _sed packages/views/layout/help-launcher.test.tsx 's|https://multica.ai/docs/fr|https://cyberagent.ng/docs.html|g'
  _sed packages/views/layout/help-launcher.test.tsx 's|https://multica.ai/docs/ja|https://cyberagent.ng/docs.html|g'
  _sed packages/views/layout/help-launcher.test.tsx 's|https://multica.ai/docs/ko|https://cyberagent.ng/docs.html|g'
  _sed packages/views/layout/help-launcher.test.tsx 's|https://multica.ai/docs|https://cyberagent.ng/docs.html|g'

  # ── Go server tests — patch brand-name string literals in test assertions.
  #    The server runtime injects "CyberAgent Agent Runtime" (rebranded from
  #    "Multica Agent Runtime") into agent config files. Go tests that assert
  #    on this string must check for the rebranded value, not the upstream one.
  #    We restrict to the specific string to avoid touching functional identifiers.
  #
  #    GitHub Releases API paths in tests must follow the snapshotted upgrade
  #    redirect in server/internal/cli/update.go (DrOlu/CyberAgent). The test
  #    file is NOT snapshotted, so rewrite the path after every upstream merge.
  find server -type f -name '*_test.go' \
    ! -path '*/node_modules/*' \
    -exec sed -i \
      -e 's|Multica Agent Runtime|CyberAgent Agent Runtime|g' \
      -e 's|/repos/multica-ai/multica/releases|/repos/DrOlu/CyberAgent/releases|g' \
      {} + 2>/dev/null || true

  # Bare "18789" flakes on Linux CI: the wrapper $include path is a
  # t.TempDir() whose random suffix is decimal, so those digits can appear
  # without any user config being copied. Pin the marker to the JSON snippet.
  _sed server/internal/daemon/execenv/openclaw_config_test.go \
    's/assertEnvRootCarriesNoUserConfig(t, envRoot, "sk-user-secret", "global_one", "18789")/assertEnvRootCarriesNoUserConfig(t, envRoot, "sk-user-secret", "global_one", `"port": 18789`)/'


  # ── Docs site (.mdx) — CyberAgent's docs site (apps/docs/), so any
  #    "Multica" brand reference here is user-visible. URLs stay as-is
  #    (the .mdx files don't contain functional multica.ai URLs anyway,
  #    they use relative paths like /cli, /agents). Blanket replace is
  #    safe because there are no code identifiers in .mdx prose.
  find apps/docs/content -type f '(' -name '*.mdx' -o -name '*.md' ')' \
    -exec sed -i 's/Multica/CyberAgent/g' {} + 2>/dev/null || true

  # Feedback modal hint: upstream points users to "GitHub" for issues; we
  # point them to CyberAgent (cyberagent.ng) instead. The link href itself
  # lives in packages/views/modals/feedback.tsx (snapshotted); these two
  # sed rules rewrite the surrounding link text + lead-in across locales.
  _sed packages/views/locales/en/modals.json 's/"github_hint_link": "GitHub"/"github_hint_link": "CyberAgent"/'
  _sed packages/views/locales/en/modals.json 's/"github_hint_prefix": "Want faster handling and open discussion? Head to "/"github_hint_prefix": "Want faster handling and open discussion? Visit "/'
  _sed packages/views/locales/zh-Hans/modals.json 's/"github_hint_link": "GitHub"/"github_hint_link": "CyberAgent"/'
  _sed packages/views/locales/zh-Hans/modals.json 's/"github_hint_prefix": "想被更快处理、参与讨论？请去 "/"github_hint_prefix": "想被更快处理、参与讨论？请访问 "/'

  # ── Web app — user-visible strings (snapshotted files only restore brand)
  _sed apps/web/app/layout.tsx 's/Multica/CyberAgent/g' 2>/dev/null || true
  _sed apps/web/app/custom.css 's/Multica/CyberAgent/g' 2>/dev/null || true
  _sed apps/web/app/not-found.tsx 's/Multica/CyberAgent/g' 2>/dev/null || true
  _sed apps/web/app/not-found.test.tsx 's/返回 Multica/返回 CyberAgent/g' 2>/dev/null || true

  # Landing pages (user-facing). NO URL rewriting — multica.ai stays.
  # Twitter handle https://x.com/MulticaAI is intentionally untouched
  # (functional account, owned by upstream brand). We rebrand only the
  # surrounding display text.
  find apps/web -type f '(' -name '*.tsx' -o -name '*.ts' ')' \
    ! -path '*/node_modules/*' ! -path './.cyberagent-snapshot/*' \
    -exec sed -i \
      -e 's/Multica AI/CyberAgent/g' \
      -e 's/Multica Desktop/CyberAgent Desktop/g' \
      -e 's/Multica Cloud/CyberAgent Cloud/g' \
      -e 's/Multica Self-Hosted/CyberAgent Self-Hosted/g' \
      -e 's/Multica CLI/CyberAgent CLI/g' \
      -e 's/inside Multica/inside CyberAgent/g' \
      -e 's/在 Multica/在 CyberAgent/g' \
      {} + 2>/dev/null || true

  # Landing header: the brand wordmark is rendered as the lowercase JSX
  # text "multica" on a line by itself (see apps/web/features/landing/
  # components/landing-header.tsx). We can't put this file in the snapshot
  # manifest because upstream actively redesigns the header (nav links,
  # mobile drawer, type-shape churn) and a stale snapshot breaks the
  # TypeScript build. Instead we let upstream's file flow through and
  # rewrite only the wordmark line here.
  #
  # The whole-line anchors (^...$) are deliberate: this pattern must NOT
  # match the @multica/* import specifiers on lines 6-8 of the same file,
  # nor any other "multica" occurrence in URLs, comments, or identifiers.
  _sed apps/web/features/landing/components/landing-header.tsx \
    's/^\([[:space:]]*\)multica$/\1cyberagent/'

  # Landing i18n FAQ: upstream ships a WeChat IM-channel FAQ entry
  # (MUL-8549) as the first item of faq.items in every locale. en.ts and
  # zh.ts are snapshotted (no WeChat FAQ in the fork), but ja.ts and ko.ts
  # flow through from upstream and would keep 8 items — breaking the
  # locale-parity test in inline-links.test.ts. Delete the one-line FAQ
  # entry wherever upstream reintroduces it. The question: "WeChat anchor
  # only matches the single-line FAQ object shape; feature-section
  # WeChat copy uses different line shapes and is intentionally kept.
  _sed apps/web/features/landing/i18n/ja.ts '/question: "WeChat /d'
  _sed apps/web/features/landing/i18n/ko.ts '/question: "WeChat /d'

  # landing components/shared.tsx: keep the display githubUrl constant
  # pointed at the fork repo (DrOlu/CyberAgent). Upstream keeps it at
  # multica-ai/multica; this file is NOT snapshotted, so every merge brings
  # the upstream URL back and the structured-data JSON-LD (Organization
  # .sameAs) renders the wrong repo. Scoped to this one display constant —
  # github.com/multica-ai/multica stays functional everywhere else (see
  # POLICY above).
  _sed apps/web/features/landing/components/shared.tsx \
    's|https://github\.com/multica-ai/multica|https://github.com/DrOlu/CyberAgent|g'

  # Landing structured-data test: upstream's structured-data.test.ts asserts
  # the upstream repo URL in the Organization.sameAs JSON-LD, but the fork's
  # landing components/shared.tsx points githubUrl at the fork repo
  # (DrOlu/CyberAgent). The test flows through from upstream on every sync,
  # so rewrite only this assertion here. Scoped to this one test file —
  # github.com/multica-ai/multica stays functional everywhere else (see
  # POLICY above).
  _sed apps/web/features/landing/structured-data.test.ts \
    's|https://github\.com/multica-ai/multica|https://github.com/DrOlu/CyberAgent|g'

  # Landing llms-txt test: upstream's llms-txt.test.ts asserts the upstream
  # licensing copy ("Using Multica inside your own organization is free"),
  # but the generated llms.txt renders the fork's snapshot en.ts, which says
  # "Using CyberAgent inside ...". Same class as the structured-data rule
  # above: rewrite only the assertion in this test file.
  _sed apps/web/features/landing/llms-txt.test.ts \
    's|Using Multica inside your own organization|Using CyberAgent inside your own organization|g'

  # Landing pricing copy (pricing-<locale>.ts flows via merge, NOT snapshotted).
  # The ts/tsx rules above cover "Multica Cloud" but miss the standalone brand
  # name in the self-host headings and FAQ (MUL-9419 pricing page, sync
  # 2026-12-14). Rewrite only those display strings; support@multica.ai stays
  # (functional, per POLICY). ja/ko pricing modules are intentionally left as
  # upstream — the ja/ko landing dictionaries are not rebranded either.
  _sed apps/web/features/landing/i18n/pricing-en.ts 's/Self-hosting Multica?/Self-hosting CyberAgent?/g'
  _sed apps/web/features/landing/i18n/pricing-en.ts 's/Can I self-host Multica?/Can I self-host CyberAgent?/g'
  _sed apps/web/features/landing/i18n/pricing-zh.ts 's/想自己部署 Multica？/想自己部署 CyberAgent？/g'
  _sed apps/web/features/landing/i18n/pricing-zh.ts 's/可以自己部署 Multica 吗？/可以自己部署 CyberAgent 吗？/g'

  # ── Server Go files — prompt strings and user-visible text only.
  # NO URL or import-path rewrites here. The release-upgrade redirect to
  # DrOlu/CyberAgent in server/internal/cli/update.go is preserved via
  # the snapshot manifest.
  find server -type f -name '*.go' \
    ! -path '*/node_modules/*' ! -path './.cyberagent-snapshot/*' \
    -exec sed -i \
      -e 's|Multica Agent Runtime|CyberAgent Agent Runtime|g' \
      -e 's|Multica platform|CyberAgent platform|g' \
      -e 's|Multica CLI|CyberAgent CLI|g' \
      -e 's|Multica Desktop|CyberAgent Desktop|g' \
      -e 's|Multica API|CyberAgent API|g' \
      -e 's|Multica AI|CyberAgent|g' \
      -e 's|Your Multica verification code|Your CyberAgent verification code|g' \
      -e 's|open Multica resource URLs|open CyberAgent resource URLs|g' \
      -e 's|Log in to Multica|Log in to CyberAgent|g' \
      -e 's|Logged in to Multica|Logged in to CyberAgent|g' \
      {} + 2>/dev/null || true

  # ── Desktop renderer / main process — user-visible strings + protocol ──
  # The cyberagent:// protocol is part of the desktop app identity (deep
  # links into our installed app), not a functional server URL.
  find apps/desktop/src -type f '(' -name '*.ts' -o -name '*.tsx' -o -name '*.html' ')' \
    ! -path '*/node_modules/*' \
    -exec sed -i \
      -e 's|Multica Desktop|CyberAgent Desktop|g' \
      -e 's|Multica Desktop App|CyberAgent Desktop|g' \
      -e 's|Multica\\.app|CyberAgent.app|g' \
      -e 's|multica://|cyberagent://|g' \
      {} + 2>/dev/null || true

  # The bare scheme string (no trailing //) escapes the rule above. The
  # shared parser compares WHATWG URL.protocol, which is always scheme + ":".
  # Without this, upstream syncs restore `multica:` there while the blanket
  # rule rebrands every test URL to cyberagent:// — the mismatch that broke
  # issue-deep-link tests (CI run 42672933737).
  _sed apps/desktop/src/shared/issue-deep-link.ts 's|"multica:"|"cyberagent:"|g'

  # Same trap, new file (upstream MUL-11059-era app-connect flow, CI run
  # 48431870563): parseAppConnectDeepLink compares URL.protocol (bare scheme
  # + ":") while the blanket rule above rebrands its tests and doc comment
  # to cyberagent://. Keep the parser in step with the registered scheme.
  _sed apps/desktop/src/shared/app-connect-deep-link.ts 's|"multica:"|"cyberagent:"|g'

  # packages/views builds the Desktop auth-callback deep link for apps/web
  # (buildDesktopCallbackUrl). It must match the desktop's registered scheme
  # (cyberagent) — upstream syncs restore `multica://` here and the apps/web
  # auth handoff tests catch the drift (CI run 46606967724).
  _sed packages/views/auth/google-oauth-state.ts 's|multica://|cyberagent://|g'
  _sed packages/views/auth/google-oauth-state.test.ts 's|multica://|cyberagent://|g'

  # packages/core/desktop-handoff builds the OS deep link apps/web hands off
  # (buildDesktopDeepLinkUrl + launchDesktopDeepLink, incl. the startsWith
  # scheme guard in browser.ts). It must match the desktop's registered
  # scheme (cyberagent) — upstream syncs restore `multica://` here while the
  # blanket apps/web rule rebrands the consuming tests to cyberagent://, the
  # mismatch that broke CI run 51811857437.
  _sed packages/core/desktop-handoff/deep-link.ts 's|multica://|cyberagent://|g'
  _sed packages/core/desktop-handoff/browser.ts 's|multica://|cyberagent://|g'
  _sed packages/core/desktop-handoff/desktop-handoff.test.ts 's|multica://|cyberagent://|g'

  # ── Web — OS deep-link protocol handoff to the desktop app ────────────
  # apps/web only emits multica:// for OS deep links (auth callback redirect
  # and open-issue handoff). Those MUST match the desktop's registered
  # scheme (electron-builder.yml registers cyberagent), or the OS routes the
  # link nowhere and login/issue handoff silently dies.
  find apps/web -type f '(' -name '*.ts' -o -name '*.tsx' ')' \
    ! -path '*/node_modules/*' \
    -exec sed -i -e 's|multica://|cyberagent://|g' \
    {} + 2>/dev/null || true

  # ── Styles (CSS) ───────────────────────────────────────────────────────
  find . -type f -name '*.css' \
    ! -path './.git/*' ! -path './node_modules/*' ! -path './.cyberagent-snapshot/*' \
    -exec sed -i 's/Multica/CyberAgent/g' {} + 2>/dev/null || true

  # ── Type scale: upstream writes Tailwind's default font sizes; CyberAgent's
  #    design system uses role-named steps. Convert the defaults so the
  #    type-scale guard (apps/web/app/type-scale.test.ts) stays green after
  #    every sync. Scoped to the .ts/.tsx in the dirs the guard scans —
  #    apps/mobile and apps/docs keep Tailwind's default scale on purpose and
  #    are excluded. Mapping mirrors the token sizes exactly:
  #      xs(12)→caption  sm(14)→body  base(16)→title-sm  lg(18)→title
  #      xl(20)→title-lg  2xl(24)→display-sm
  #    text-3xl (30px) has no role step and is left unconverted; if upstream
  #    introduces it the guard flags it for a manual mapping.
  find packages/ui packages/views apps/web apps/desktop/src \
    -type f '(' -name '*.ts' -o -name '*.tsx' ')' \
    ! -name '*.test.ts' ! -name '*.test.tsx' \
    ! -path '*/node_modules/*' \
    -exec sed -i \
      -e 's/\btext-xs\b/text-caption/g' \
      -e 's/\btext-sm\b/text-body/g' \
      -e 's/\btext-base\b/text-title-sm/g' \
      -e 's/\btext-lg\b/text-title/g' \
      -e 's/\btext-xl\b/text-title-lg/g' \
      -e 's/\btext-2xl\b/text-display-sm/g' \
      {} + 2>/dev/null || true

  echo "Rebrand substitutions complete."
}

# ── Phase 3: Reconcile apps/desktop/package.json ─────────────────────────────
# This file is INTENTIONALLY NOT snapshotted so upstream's dep changes flow
# through every sync. Only the 3 brand-identity fields need overwriting.
# Using node (already on CI) for JSON-safe edits — never sed on JSON.
reconcile_desktop_pkg() {
  local pkg="apps/desktop/package.json"
  if [ ! -f "$pkg" ]; then
    echo "::warning::$pkg not found — skipping reconcile"
    return 0
  fi
  if ! command -v node >/dev/null 2>&1; then
    echo "::warning::node not available — skipping desktop package.json reconcile"
    return 0
  fi

  echo "Reconciling brand fields in $pkg..."
  node -e '
    const fs = require("node:fs");
    const path = "apps/desktop/package.json";
    const pkg = JSON.parse(fs.readFileSync(path, "utf8"));

    // Brand-only overrides. If upstream renames any of these keys, the
    // override is harmlessly added as a new key — we never drop upstream
    // fields, we only overwrite these three.
    pkg.productName = "CyberAgent";
    pkg.description = "CyberAgent Desktop — native desktop client for the CyberAgent platform.";
    pkg.homepage = "https://github.com/DrOlu/CyberAgent";

    fs.writeFileSync(path, JSON.stringify(pkg, null, 2) + "\n");
    console.log("[reconcile_desktop_pkg] applied: productName, description, homepage");
  '
}

# ── Phase 4: Reconcile root package.json ─────────────────────────────────────
# Root package.json is manifest-owned, so upstream additions to it never flow
# in through syncs. The pnpm patches (patches/*.patch, apps/mobile/patches/*)
# ship as files but only take effect when declared under pnpm
# .patchedDependencies — a dropped declaration silently unpatches
# @tiptap/y-tiptap and fails collaboration-caret-restore.test.ts. Restore the
# declaration whenever a patch file exists without one (MUL CI 2026-11-22).
reconcile_root_pkg() {
  if [ ! -f package.json ]; then
    echo "::warning::package.json not found — skipping root reconcile"
    return 0
  fi
  if ! command -v node >/dev/null 2>&1; then
    echo "::warning::node not available — skipping root package.json reconcile"
    return 0
  fi

  echo "Reconciling patchedDependencies in package.json..."
  node -e '
    const fs = require("node:fs");
    const path = "package.json";
    const pkg = JSON.parse(fs.readFileSync(path, "utf8"));
    pkg.pnpm = pkg.pnpm || {};
    pkg.pnpm.patchedDependencies = pkg.pnpm.patchedDependencies || {};
    let changed = false;
    const known = [
      ["expo-modules-core@57.0.21", "apps/mobile/patches/expo-modules-core@57.0.21.patch"],
      ["@tiptap/y-tiptap@3.3.1", "patches/@tiptap__y-tiptap@3.3.1.patch"],
      ["micromark-extension-gfm-autolink-literal@2.1.0", "patches/micromark-extension-gfm-autolink-literal@2.1.0.patch"],
    ];
    for (const [name, patchPath] of known) {
      if (fs.existsSync(patchPath) && !pkg.pnpm.patchedDependencies[name]) {
        pkg.pnpm.patchedDependencies[name] = patchPath;
        changed = true;
        console.log(`[reconcile_root_pkg] restored patchedDependency ${name}`);
      }
    }
    if (changed) {
      fs.writeFileSync(path, JSON.stringify(pkg, null, 2) + "\n");
      console.log("[reconcile_root_pkg] package.json updated — regenerate pnpm-lock.yaml (pnpm install) so the patches are recorded");
    } else {
      console.log("[reconcile_root_pkg] patchedDependencies already complete");
    }
  '
}

# ── Main ─────────────────────────────────────────────────────────────────────
case "$PHASE" in
  --restore) restore_files ;;
  --rebrand) rebrand_substitutions ;;
  --reconcile-desktop-pkg) reconcile_desktop_pkg ;;
  --reconcile-root-pkg) reconcile_root_pkg ;;
  all)
    restore_files
    rebrand_substitutions
    reconcile_desktop_pkg
    reconcile_root_pkg
    ;;
  *) echo "Usage: $0 [--restore|--rebrand|--reconcile-desktop-pkg|all]" >&2; exit 1 ;;
esac
