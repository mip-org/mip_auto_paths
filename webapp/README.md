# auto_paths webapp

Browser evaluation of AI-generated `mip.yaml` paths against
`auto_determine_paths`. Download a package zip from its MATLAB File Exchange
page and drop it into the app: the zip is extracted and normalized in the
browser (same rules as `harness/fetch_sources.sh`), the detector runs on the
tree under [numbl](https://github.com/flatironinstitute/numbl), an AI agent
(OpenRouter, user-supplied key and model) writes a `mip.yaml` from the same
tree using `../agent_prompt.md`, and the two path sets are diffed.

The zip is user-uploaded rather than fetched from the File Exchange because
mathworks.com returns 403 to datacenter egress (Cloudflare Workers, public
CORS proxies), so in-browser download is not possible.

The detector source (`../auto_determine_paths.m`), the numbl shims, and the
agent prompt are imported at build time from the parent directory, so the app
always evaluates the checked-in versions.

## Develop

```
npm install
npm run dev
```

## Test

`npm run test:detector [name ...]` runs the exact detector code path the web
worker uses (numbl + virtual file system) on `../cache/<name>@fex/repo` trees
and diffs against the checked-in `../fex/<name>/mip.yaml` ground truth.
Requires the cache to be populated (`../harness/fetch_sources.sh`).

## Deploy

Pushing to `main` builds and deploys to GitHub Pages via
`.github/workflows/deploy-webapp.yml` (the repo's Pages source is set to
"GitHub Actions").
