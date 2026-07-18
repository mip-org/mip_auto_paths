import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig({
  // Relative base so the build works at any GitHub Pages path.
  base: "./",
  plugins: [react()],
  server: {
    fs: {
      // The detector sources and agent prompt are imported ?raw from the
      // parent auto_paths directory.
      allow: [".."],
    },
  },
});
