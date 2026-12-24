# Pastry website

Plain HTML, CSS, and one script, no build step. `demo.js` is the "Try it here" strip: a lite Pastry that keeps clips in memory and never sends them anywhere. Its look copies `Sources/Pastry/Design`, so update both together. Deploy on Cloudflare: connect this repo, set the root directory to `site`,
leave the build command empty, and set the output directory to `.`.

Preview locally: `python3 -m http.server -d site`.

Format with `mise run format` and check with `mise run lint` (oxfmt and oxlint, pinned in `mise.toml`).
