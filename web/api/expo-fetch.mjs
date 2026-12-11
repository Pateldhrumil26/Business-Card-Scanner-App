export default async function handler(req, res) {
  const rawUrl = Array.isArray(req.query?.url) ? req.query.url[0] : req.query?.url;
  const targetUrl = typeof rawUrl === 'string' ? rawUrl.trim() : '';

  if (!targetUrl || (!targetUrl.startsWith('http://') && !targetUrl.startsWith('https://'))) {
    res.status(400).json({ ok: false, error: 'Missing or invalid url query parameter.' });
    return;
  }

  let parsed;
  try {
    parsed = new URL(targetUrl);
  } catch {
    res.status(400).json({ ok: false, error: 'Invalid URL.' });
    return;
  }

  // Block loopback / private addresses (SSRF protection)
  const host = parsed.hostname.toLowerCase();
  if (
    host === 'localhost' ||
    host === '127.0.0.1' ||
    host === '::1' ||
    host.startsWith('10.') ||
    host.startsWith('192.168.') ||
    /^172\.(1[6-9]|2\d|3[01])\./.test(host)
  ) {
    res.status(403).json({ ok: false, error: 'Private network hosts are not allowed.' });
    return;
  }

  try {
    const upstream = await fetch(parsed.href, {
      headers: {
        'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36',
        Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
      },
      redirect: 'follow',
      signal: AbortSignal.timeout(12000),
    });

    if (!upstream.ok) {
      const cf = upstream.headers.get('cf-mitigated') || '';
      res.status(200).json({
        ok: false,
        status: upstream.status,
        error: cf ? `HTTP ${upstream.status} (Cloudflare)` : `HTTP ${upstream.status}`,
      });
      return;
    }

    const html = await upstream.text();
    res.status(200).json({ ok: true, status: upstream.status, html });
  } catch (err) {
    res.status(200).json({
      ok: false,
      error: err instanceof Error ? err.message : 'Fetch failed',
    });
  }
}
