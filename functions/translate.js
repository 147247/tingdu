// Cloudflare Pages Function：中英互译代理（免费额度）
// 路由 GET /translate?q=...&tl=en|zh-CN
// 服务器端依次尝试：谷歌公开翻译（质量好，429 时短重试）→ MyMemory（免费、无 key）。
// 返回 JSON { text, detected }，带 CORS 头供页面 fetch 使用。
function json(obj) {
  return new Response(JSON.stringify(obj), {
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
      'Cache-Control': 'no-store'
    }
  });
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function translateGoogle(q, tl) {
  const url =
    'https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&tl=' +
    encodeURIComponent(tl) + '&dt=t&q=' + encodeURIComponent(q);
  let resp = await fetch(url, { headers: { 'User-Agent': 'Mozilla/5.0' } });
  if (resp.status === 429) {
    await sleep(900);
    resp = await fetch(url, { headers: { 'User-Agent': 'Mozilla/5.0' } });
  }
  if (!resp.ok) return null;
  let data;
  try {
    data = await resp.json();
  } catch (_) {
    return null; // 非 JSON（如验证页/错误页）按失败处理，交给备用通道
  }
  let text = '';
  if (Array.isArray(data) && Array.isArray(data[0])) {
    text = data[0]
      .map((seg) => (Array.isArray(seg) ? seg[0] || '' : ''))
      .join('');
  }
  text = (text || '').trim();
  if (!text) return null;
  const detected = Array.isArray(data) && data[2] ? String(data[2]) : '';
  return { text: text, detected: detected };
}

async function translateMyMemory(q, tl) {
  const lp = tl === 'zh-CN' ? 'en|zh-CN' : 'zh-CN|en';
  const url =
    'https://api.mymemory.translated.net/get?q=' + encodeURIComponent(q) +
    '&langpair=' + encodeURIComponent(lp);
  const resp = await fetch(url, { headers: { 'User-Agent': 'Mozilla/5.0' } });
  if (!resp.ok) return null;
  let data;
  try {
    data = await resp.json();
  } catch (_) {
    return null;
  }
  const text = (data && data.responseData && data.responseData.translatedText) || '';
  if (!text || !String(text).trim()) return null;
  return { text: String(text).trim(), detected: '' };
}

export async function onRequestGet(context) {
  const url = new URL(context.request.url);
  const q = (url.searchParams.get('q') || '').trim().slice(0, 3000);
  const tl = url.searchParams.get('tl') === 'zh-CN' ? 'zh-CN' : 'en';
  if (!q) {
    return new Response('missing q', { status: 400 });
  }

  const google = await translateGoogle(q, tl);
  if (google) return json(google);

  let mymemory = await translateMyMemory(q, tl);
  if (!mymemory) {
    await sleep(400); // 免费接口偶发失败，短重试一次
    mymemory = await translateMyMemory(q, tl);
  }
  if (mymemory) return json(mymemory);

  return new Response('translate failed', { status: 502 });
}
