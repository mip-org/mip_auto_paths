/**
 * Zip extraction, mirroring harness/fetch_sources.sh normalize_repo:
 * unwrap lone top-level dirs (GitHub/FEX zip wrappers), .mltbx payloads
 * ([Content_Types].xml + fsroot/ -> use fsroot/), lone nested archives,
 * and drop __MACOSX. The user downloads the package zip from its File
 * Exchange page themselves and drops it into the app (mathworks.com blocks
 * datacenter egress, so in-browser download isn't possible).
 */
import { unzipSync, gunzipSync } from "fflate";
import type { PkgFile, PkgTree } from "./types";

interface RawEntry {
  path: string; // normalized, no leading/trailing slashes
  isDir: boolean;
  content: Uint8Array | null;
}

function entriesFromZip(data: Uint8Array): RawEntry[] {
  const unzipped = unzipSync(data);
  const entries: RawEntry[] = [];
  for (const [name, content] of Object.entries(unzipped)) {
    const isDir = name.endsWith("/");
    const path = name.replace(/\\/g, "/").replace(/\/+$/, "").replace(/^\/+/, "");
    if (!path) continue;
    entries.push({ path, isDir, content: isDir ? null : content });
  }
  return entries;
}

/** Minimal ustar/tar reader (plain .tar bytes). */
function entriesFromTar(data: Uint8Array): RawEntry[] {
  const entries: RawEntry[] = [];
  const dec = new TextDecoder();
  let off = 0;
  const str = (start: number, len: number) => {
    const raw = data.subarray(off + start, off + start + len);
    const end = raw.indexOf(0);
    return dec.decode(end === -1 ? raw : raw.subarray(0, end));
  };
  while (off + 512 <= data.length) {
    const name = str(0, 100);
    if (!name) break; // two zero blocks end the archive
    const size = parseInt(str(124, 12).trim() || "0", 8);
    const typeflag = str(156, 1);
    const prefix = str(345, 155);
    const full = (prefix ? prefix + "/" + name : name)
      .replace(/\/+$/, "")
      .replace(/^\.\//, "");
    const body = data.subarray(off + 512, off + 512 + size);
    if (full && full !== ".") {
      if (typeflag === "5") {
        entries.push({ path: full, isDir: true, content: null });
      } else if (typeflag === "0" || typeflag === "" || typeflag === "\0") {
        entries.push({ path: full, isDir: false, content: body.slice() });
      }
      // Symlinks, pax headers, etc. are dropped.
    }
    off += 512 + Math.ceil(size / 512) * 512;
  }
  return entries;
}

function stripPrefix(entries: RawEntry[], prefix: string): RawEntry[] {
  const out: RawEntry[] = [];
  for (const e of entries) {
    if (e.path === prefix) continue;
    if (e.path.startsWith(prefix + "/")) {
      out.push({ ...e, path: e.path.slice(prefix.length + 1) });
    }
  }
  return out;
}

function topLevelNames(entries: RawEntry[]): Map<string, boolean> {
  // name -> isDir (a name is a dir if any entry sits beneath it)
  const tops = new Map<string, boolean>();
  for (const e of entries) {
    const slash = e.path.indexOf("/");
    if (slash === -1) {
      tops.set(e.path, tops.get(e.path) || e.isDir);
    } else {
      tops.set(e.path.slice(0, slash), true);
    }
  }
  return tops;
}

/** Port of fetch_sources.sh normalize_repo. */
function normalizeEntries(entries: RawEntry[]): RawEntry[] {
  entries = entries.filter(
    (e) => !/(^|\/)__MACOSX(\/|$)/.test(e.path)
  );
  for (let round = 0; round < 3; round++) {
    const tops = topLevelNames(entries);

    // A .mltbx payload: [Content_Types].xml + fsroot/ -> use fsroot/.
    if (tops.get("fsroot") === true && tops.has("[Content_Types].xml")) {
      entries = stripPrefix(entries, "fsroot");
      continue;
    }

    if (tops.size === 1) {
      const [name, isDir] = [...tops.entries()][0];
      if (isDir) {
        // Lone top-level wrapper dir (GitHub/FEX zips).
        entries = stripPrefix(entries, name);
        continue;
      }
      // A lone archive file (old FEX zips wrapping another archive).
      const file = entries.find((e) => e.path === name && !e.isDir);
      if (file && file.content) {
        if (/\.zip$/i.test(name)) {
          entries = entriesFromZip(file.content);
          continue;
        }
        if (/\.(tar\.gz|tgz)$/i.test(name)) {
          entries = entriesFromTar(gunzipSync(file.content));
          continue;
        }
        if (/\.tar$/i.test(name)) {
          entries = entriesFromTar(file.content);
          continue;
        }
        if (/\.(tar\.z|tar\.bz2|tar\.xz)$/i.test(name)) {
          throw new Error(
            `The zip wraps a ${name} archive, which this app cannot extract in the browser`
          );
        }
      }
    }
    break;
  }
  return entries;
}

/** Extract an uploaded zip into a normalized package tree. */
export function extractPackage(zipData: Uint8Array): PkgTree {
  let entries: RawEntry[];
  try {
    entries = entriesFromZip(zipData);
  } catch {
    throw new Error("The uploaded file is not a valid zip");
  }
  entries = normalizeEntries(entries);

  const files: PkgFile[] = [];
  const dirs = new Set<string>();
  for (const e of entries) {
    if (e.isDir) {
      if (e.path) dirs.add(e.path);
    } else if (e.content) {
      files.push({ path: e.path, content: e.content });
      let d = e.path;
      for (;;) {
        const slash = d.lastIndexOf("/");
        if (slash === -1) break;
        d = d.slice(0, slash);
        dirs.add(d);
      }
    }
  }
  if (files.length === 0) {
    throw new Error("The package archive contains no files");
  }
  return { files, dirs: [...dirs].sort() };
}
