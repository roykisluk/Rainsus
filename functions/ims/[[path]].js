// Relay for IMS JSON (ims.gov.il sends no CORS header, so the browser can't call it).
//   /ims/locations -> https://ims.gov.il/he/locations_info   (175 forecast points)
//   /ims/<lid>     -> https://ims.gov.il/he/forecast_data/<lid>
const UA = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36';

export async function onRequest({ params }) {
  const p = params.path || [];
  const isLoc = p[0] === 'locations';
  if (p.length !== 1 || !(isLoc || /^\d{1,4}$/.test(p[0]))) return new Response('not found', { status: 404 });
  const ttl = isLoc ? 86400 : 900;
  const up = await fetch(`https://ims.gov.il/he/${isLoc ? 'locations_info' : 'forecast_data/' + p[0]}`, {
    headers: { 'User-Agent': UA },
    cf: { cacheTtl: ttl, cacheEverything: true },
  });
  if (!up.ok) return new Response(`IMS answered ${up.status}`, { status: 502 });
  return new Response(up.body, {
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': `private, max-age=${ttl}` },
  });
}
