import fs from 'node:fs';
import path from 'node:path';
import { defineConfig, Plugin } from 'vite';
import react from '@vitejs/plugin-react';

const sharedAnatomyDir = path.resolve(__dirname, '../mobile/assets/anatomy');

function serveSharedAnatomyAssets(): Plugin {
  return {
    name: 'ironlog-shared-anatomy-assets',
    configureServer(server) {
      server.middlewares.use('/anatomy', (req, res, next) => {
        const cleanRel = decodeURIComponent((req.url || '/').split('?')[0]).replace(/^\/+/, '');
        if (!cleanRel || cleanRel.includes('..')) {
          next();
          return;
        }
        const target = path.join(sharedAnatomyDir, cleanRel);
        if (!fs.existsSync(target) || fs.statSync(target).isDirectory()) {
          next();
          return;
        }
        if (target.endsWith('.glb')) {
          res.setHeader('Content-Type', 'model/gltf-binary');
        } else if (target.endsWith('.json')) {
          res.setHeader('Content-Type', 'application/json; charset=utf-8');
        }
        res.setHeader('Cache-Control', 'public, max-age=3600');
        fs.createReadStream(target).pipe(res);
      });
    },
    closeBundle() {
      const destDir = path.resolve(__dirname, 'dist/anatomy');
      if (!fs.existsSync(sharedAnatomyDir)) return;
      fs.mkdirSync(destDir, { recursive: true });
      for (const file of [
        'male.glb',
        'female.glb',
        // The licence of the models asks for these next to them.
        'NOTICE.txt',
        'LICENSE.txt',
        'CC-BY-SA-4.0.txt',
        'UPSTREAM-LICENSE.txt',
      ]) {
        const src = path.join(sharedAnatomyDir, file);
        if (fs.existsSync(src)) {
          fs.copyFileSync(src, path.join(destDir, file));
        }
      }
    },
  };
}

export default defineConfig({
  plugins: [react(), serveSharedAnatomyAssets()],
  build: {
    outDir: 'dist',
    sourcemap: false,
    rollupOptions: {
      output: {
        manualChunks: {
          three: ['three'],
          react: ['react', 'react-dom'],
        },
      },
    },
  },
});
