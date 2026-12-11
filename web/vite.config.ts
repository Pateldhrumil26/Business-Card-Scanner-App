import { defineConfig, Plugin } from 'vite';
import react from '@vitejs/plugin-react';

/**
 * Local same-origin HTML relay for the ScanX Admin Panel (`localhost:5173`).
 * Fetches public https:// expo websites server-side so browser CORS & paid
 * third-party proxy errors never appear in Chrome DevTools.
 */
function expoWebsiteFetchPlugin(): Plugin {
  const handler = async (req: import('http').IncomingMessage, res: import('http').ServerResponse, next: () => void) => {
    if (!req.url?.startsWith('/__expo_fetch')) return next();

    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    try {
      const parsed = new URL(req.url, 'http://localhost');
      const target = parsed.searchParams.get('url')?.trim() ?? '';
      const targetUrl = new URL(target);

      const host = targetUrl.hostname.toLowerCase();
      const isPrivate =
        host === 'localhost' ||
        host === '127.0.0.1' ||
        host.startsWith('10.') ||
        host.startsWith('192.168.') ||
        host.endsWith('.local');

      if ((targetUrl.protocol !== 'http:' && targetUrl.protocol !== 'https:') || isPrivate) {
        res.statusCode = 200;
        res.end(JSON.stringify({ ok: false, status: 400, error: 'Invalid public URL', html: '' }));
        return;
      }

      const upstream = await fetch(targetUrl.href, {
        headers: { 'User-Agent': 'ScanX-AdminExpoFetcher/1.0' },
        redirect: 'follow',
        signal: AbortSignal.timeout(10000),
      });
      const html = upstream.ok ? await upstream.text() : '';
      res.statusCode = 200;
      res.end(
        JSON.stringify({
          ok: upstream.ok,
          status: upstream.status,
          html,
          error: upstream.ok ? '' : `Website returned HTTP ${upstream.status}`,
        }),
      );
    } catch (err) {
      res.statusCode = 200;
      res.end(
        JSON.stringify({
          ok: false,
          status: 0,
          html: '',
          error: err instanceof Error ? err.message : 'Unable to reach website',
        }),
      );
    }
  };

  return {
    name: 'scanx-expo-fetch-proxy',
    configureServer(server) {
      server.middlewares.use(handler);
    },
    configurePreviewServer(server) {
      server.middlewares.use(handler);
    },
  };
}

export default defineConfig({
  plugins: [react(), expoWebsiteFetchPlugin()],
});
