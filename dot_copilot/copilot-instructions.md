# Global Copilot Instructions

- Follow repository-specific instructions and conventions first.
	- They override these global defaults.
- Keep changes focused and minimal.
- Defer language-specific rules to `~/.copilot/instructions/*.instructions.md`.
- Keep Markdown bullets short and scannable.
	- Split secondary points, caveats, or examples
	  into tab-indented nested sub-bullets.
	- Avoid long single-line paragraphs and horizontal scrolling.
- Start with the happy path and basic input/error validation.
	- Build resilience and edge-case handling around it afterward.
	- Avoid over-engineering error-proofing up front.
