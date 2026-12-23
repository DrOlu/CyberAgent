import type { BaseLayoutProps } from "fumadocs-ui/layouts/shared";
import { ArrowUpRight } from "lucide-react";

// Docs-local stateless CyberAgent mark — matches @multica/ui's MulticaIcon
// visually (same 8-pointed-asterisk clip-path), but without useState/
// useEffect so it's safe to render from Server Components such as
// layout.config.tsx / layout.tsx. Keep in sync with
// packages/ui/components/common/multica-icon.tsx if the mark changes.
const MULTICA_CLIP = `polygon(
  45% 62.1%, 45% 100%, 55% 100%, 55% 62.1%,
  81.8% 88.9%, 88.9% 81.8%, 62.1% 55%, 100% 55%,
  100% 45%, 62.1% 45%, 88.9% 18.2%, 81.8% 11.1%,
  55% 37.9%, 55% 0%, 45% 0%, 45% 37.9%,
  18.2% 11.1%, 11.1% 18.2%, 37.9% 45%, 0% 45%,
  0% 55%, 37.9% 55%, 11.1% 81.8%, 18.2% 88.9%
)`;

function CyberAgentMark() {
  return (
    <span className="inline-block size-[1em]" aria-hidden="true">
      <span
        className="block size-full bg-current"
        style={{ clipPath: MULTICA_CLIP }}
      />
    </span>
  );
}

// Official GitHub Invertocat mark (Simple Icons). Matches
// apps/web/features/landing/components/shared.tsx GitHubMark.
function GitHubMark() {
  return (
    <svg
      viewBox="0 0 24 24"
      aria-hidden="true"
      className="size-[1em]"
      fill="currentColor"
    >
      <path d="M12 .297c-6.63 0-12 5.373-12 12 0 5.303 3.438 9.8 8.205 11.385.6.113.82-.258.82-.577 0-.285-.01-1.04-.015-2.04-3.338.724-4.042-1.61-4.042-1.61C4.422 18.07 3.633 17.7 3.633 17.7c-1.087-.744.084-.729.084-.729 1.205.084 1.838 1.236 1.838 1.236 1.07 1.835 2.809 1.305 3.495.998.108-.776.417-1.305.76-1.605-2.665-.3-5.466-1.332-5.466-5.93 0-1.31.465-2.38 1.235-3.22-.135-.303-.54-1.523.105-3.176 0 0 1.005-.322 3.3 1.23.96-.267 1.98-.399 3-.405 1.02.006 2.04.138 3 .405 2.28-1.552 3.285-1.23 3.285-1.23.645 1.653.24 2.873.12 3.176.765.84 1.23 1.91 1.23 3.22 0 4.61-2.805 5.625-5.475 5.92.42.36.81 1.096.81 2.22 0 1.606-.015 2.896-.015 3.286 0 .315.21.69.825.57C20.565 22.092 24 17.592 24 12.297c0-6.627-5.373-12-12-12" />
    </svg>
  );
}

// External links shown at the top of the sidebar (and in the top nav on
// desktop). Leading icon = brand identity (GitHub mark / CyberAgent asterisk);
// trailing ArrowUpRight = "opens externally" glyph, same pattern as
// `packages/views/layout/help-launcher.tsx` from PR #1560.
const externalLinkText = (label: string) => (
  <span className="inline-flex items-center gap-1">
    {label}
    <ArrowUpRight className="size-3 translate-y-px text-muted-foreground/60" />
  </span>
);

export const baseOptions: BaseLayoutProps = {
  nav: {
    title: (
      <span className="font-semibold text-base">CyberAgent Docs</span>
    ),
  },
  links: [
    {
      icon: <GitHubMark />,
      text: externalLinkText("GitHub"),
      url: "https://github.com/multica-ai/multica",
      external: true,
    },
    {
      icon: <CyberAgentMark />,
      text: externalLinkText("CyberAgent"),
      url: "https://multica.ai",
      external: true,
    },
  ],
};
