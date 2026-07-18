/**
 * Web worker that runs the detector off the main thread (executeCode is
 * synchronous and a large package walk can take a while).
 */
import detectorSrc from "../../../auto_determine_paths.m?raw";
import isvarnameSrc from "../../../harness/shims/isvarname.m?raw";
import fileattribSrc from "../../../harness/shims/fileattrib.m?raw";
import { runDetectorCore } from "./detectorCore";
import type { PkgTree } from "../types";

self.onmessage = (e: MessageEvent<PkgTree>) => {
  try {
    const result = runDetectorCore(e.data, {
      detector: detectorSrc,
      shims: [
        { name: "isvarname.m", source: isvarnameSrc },
        { name: "fileattrib.m", source: fileattribSrc },
      ],
    });
    self.postMessage({ ok: true as const, result });
  } catch (err) {
    self.postMessage({
      ok: false as const,
      error: err instanceof Error ? err.message : String(err),
    });
  }
};
