/**
 * Node-side check of the webapp's detector wiring: load cached fex samples
 * from ../cache/<name>@fex/repo, run runDetectorCore (the exact code the web
 * worker runs), expand the checked-in ground-truth mip.yaml with compare.ts,
 * and diff. Passing samples should match the ground truth exactly, the same
 * way run_eval.sh reports them.
 *
 *   npm run test:detector            # default sample set
 *   npm run test:detector -- crameri # specific fex names
 */
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import {
  buildDirIndex,
  expandEntries,
  normPath,
  parseMipYaml,
} from "../src/compare";
import { runDetectorCore } from "../src/detector/detectorCore";
import type { PkgFile, PkgTree } from "../src/types";

const AUTO_PATHS = join(import.meta.dirname, "..", "..");

// fex samples the detector passes per README (avoid the 4 known gaps).
const DEFAULT_SAMPLES = [
  "spider_plot",
  "allcomb",
  "crameri",
  "inpaint_nans",
  "stltools",
  "delta-sigma-toolbox",
];

function loadTree(root: string): PkgTree {
  const files: PkgFile[] = [];
  const dirs: string[] = [];
  const walk = (rel: string) => {
    const abs = rel === "" ? root : join(root, rel);
    for (const name of readdirSync(abs)) {
      const childRel = rel === "" ? name : `${rel}/${name}`;
      const st = statSync(join(root, childRel));
      if (st.isDirectory()) {
        dirs.push(childRel);
        walk(childRel);
      } else if (st.isFile()) {
        files.push({
          path: childRel,
          content: new Uint8Array(readFileSync(join(root, childRel))),
        });
      }
    }
  };
  walk("");
  return { files, dirs };
}

function setEq(a: string[], b: string[]): boolean {
  const A = new Set(a.map(normPath));
  const B = new Set(b.map(normPath));
  return A.size === B.size && [...A].every((x) => B.has(x));
}

function report(section: string, agent: string[], auto: string[]): boolean {
  if (setEq(agent, auto)) return true;
  const A = new Set(agent.map(normPath));
  const B = new Set(auto.map(normPath));
  console.log(`    ${section}: MISMATCH`);
  for (const p of A) if (!B.has(p)) console.log(`      gt only:       ${p}`);
  for (const p of B) if (!A.has(p)) console.log(`      detector only: ${p}`);
  return false;
}

const names = process.argv.slice(2).length
  ? process.argv.slice(2)
  : DEFAULT_SAMPLES;

const detectorSources = {
  detector: readFileSync(join(AUTO_PATHS, "auto_determine_paths.m"), "utf-8"),
  shims: ["isvarname.m", "fileattrib.m"].map((name) => ({
    name,
    source: readFileSync(join(AUTO_PATHS, "harness", "shims", name), "utf-8"),
  })),
};

let failures = 0;
for (const name of names) {
  const repo = join(AUTO_PATHS, "cache", `${name}@fex`, "repo");
  const gtYaml = join(AUTO_PATHS, "fex", name, "mip.yaml");
  console.log(`== ${name}`);
  const tree = loadTree(repo);
  const t0 = Date.now();
  const result = runDetectorCore(tree, detectorSources);
  const elapsed = Date.now() - t0;

  const gt = parseMipYaml(readFileSync(gtYaml, "utf-8"));
  const index = buildDirIndex(tree);
  const gtPaths = expandEntries(gt.paths, index);
  if (gtPaths.missing.length) {
    console.log(`    (gt paths not in tree: ${gtPaths.missing.join(", ")})`);
  }

  let ok = report("paths", gtPaths.paths, result.paths);
  const groups = new Set([
    ...Object.keys(gt.extraPaths),
    ...Object.keys(result.extra),
  ]);
  for (const g of [...groups].sort()) {
    const gtGroup = expandEntries(gt.extraPaths[g] ?? [], index);
    ok = report(`extra:${g}`, gtGroup.paths, result.extra[g] ?? []) && ok;
  }
  console.log(`    ${ok ? "PASS" : "FAIL"} (${tree.files.length} files, ${elapsed} ms)`);
  if (!ok) failures++;
}

if (failures) {
  console.log(`\n${failures} sample(s) failed`);
  process.exit(1);
}
console.log("\nall samples passed");
