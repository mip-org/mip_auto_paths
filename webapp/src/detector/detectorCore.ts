/**
 * Run auto_determine_paths on a package tree using the numbl engine and an
 * in-memory virtual file system. Pure — usable from the web worker and from
 * the Node test harness (the caller supplies the .m sources).
 */
import {
  executeCode,
  VirtualFileSystem,
  BrowserFileIOAdapter,
  BrowserSystemAdapter,
} from "numbl";
import type { DetectorResult, PkgTree } from "../types";

export interface DetectorSources {
  /** auto_determine_paths.m */
  detector: string;
  /** harness/shims/*.m — builtins numbl lacks */
  shims: { name: string; source: string }[];
}

const PKG_ROOT = "/pkg";

const DRIVER = `
[p, e] = auto_determine_paths('${PKG_ROOT}');
out = struct();
out.paths = p;
out.extra = e;
fprintf('###RESULT###%s###END###\\n', jsonencode(out));
`;

export function runDetectorCore(
  tree: PkgTree,
  sources: DetectorSources
): DetectorResult {
  const vfs = new VirtualFileSystem();
  for (const d of tree.dirs) {
    vfs.mkdir(`${PKG_ROOT}/${d}`);
  }
  for (const f of tree.files) {
    vfs.writeFile(`${PKG_ROOT}/${f.path}`, f.content);
  }
  vfs.clearChangeTracking();

  const fileIO = new BrowserFileIOAdapter(vfs);
  const system = new BrowserSystemAdapter(vfs);

  const workspaceFiles = [
    { name: "/tools/auto_determine_paths.m", source: sources.detector },
    ...sources.shims.map((s) => ({
      name: `/tools/shims/${s.name}`,
      source: s.source,
    })),
  ];

  const outputs: string[] = [];
  executeCode(
    DRIVER,
    {
      onOutput: (t) => outputs.push(t),
      fileIO,
      system,
      displayResults: false,
      implicitCwdPath: null,
    },
    workspaceFiles,
    "/driver.m",
    ["/tools", "/tools/shims"]
  );

  const all = outputs.join("");
  const m = all.match(/###RESULT###([\s\S]*?)###END###/);
  if (!m) {
    throw new Error(
      "Detector produced no result. Output was:\n" + all.slice(-2000)
    );
  }
  const parsed = JSON.parse(m[1]) as {
    paths: string[] | string | null;
    extra: Record<string, string[] | string> | unknown[] | null;
  };

  const asList = (v: string[] | string | null | undefined): string[] => {
    if (v == null) return [];
    return Array.isArray(v) ? v : [v];
  };

  const extra: Record<string, string[]> = {};
  if (parsed.extra && !Array.isArray(parsed.extra)) {
    for (const [k, v] of Object.entries(parsed.extra)) {
      extra[k] = asList(v);
    }
  }
  return { paths: asList(parsed.paths), extra };
}
