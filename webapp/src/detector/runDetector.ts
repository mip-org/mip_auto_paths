import type { DetectorResult, PkgTree } from "../types";

/** Run the detector in a dedicated worker; resolves with its result. */
export function runDetector(tree: PkgTree): Promise<DetectorResult> {
  return new Promise((resolve, reject) => {
    const worker = new Worker(new URL("./worker.ts", import.meta.url), {
      type: "module",
    });
    worker.onmessage = (
      e: MessageEvent<
        { ok: true; result: DetectorResult } | { ok: false; error: string }
      >
    ) => {
      worker.terminate();
      if (e.data.ok) resolve(e.data.result);
      else reject(new Error(e.data.error));
    };
    worker.onerror = (e) => {
      worker.terminate();
      reject(new Error(`Detector worker failed: ${e.message}`));
    };
    worker.postMessage(tree);
  });
}
