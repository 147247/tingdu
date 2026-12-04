// Cloudflare Pages Function：百度发音转发代理（免费额度）
// 路由 GET /tts?lan=zh|en&text=...&spd=...
// 由服务器端转发 fanyi.baidu.com/gettts：服务器请求无浏览器 Referer，
// 百度正常返回 mp3；同时响应带 CORS 头，供页面 fetch 备用发音引擎使用。
export async function onRequestGet(context) {
  const url = new URL(context.request.url);
  const lan = url.searchParams.get('lan') === 'en' ? 'en' : 'zh';
  const text = (url.searchParams.get('text') || '').trim().slice(0, 180);
  const spd = url.searchParams.get('spd') || (lan === 'zh' ? '5' : '3');
  if (!text) {
    return new Response('missing text', { status: 400 });
  }
  const target =
    'https://fanyi.baidu.com/gettts?lan=' + encodeURIComponent(lan) +
    '&text=' + encodeURIComponent(text) +
    '&spd=' + encodeURIComponent(spd) + '&source=web';
  try {
    const resp = await fetch(target, { headers: { 'User-Agent': 'Mozilla/5.0' } });
    if (!resp.ok) {
      return new Response('upstream ' + resp.status, { status: 502 });
    }
    const body = await resp.arrayBuffer();
    if (!body.byteLength) {
      return new Response('upstream empty', { status: 502 });
    }
    return new Response(body, {
      headers: {
        'Content-Type': 'audio/mpeg',
        'Access-Control-Allow-Origin': '*',
        'Cache-Control': 'no-store'
      }
    });
  } catch (e) {
    return new Response('proxy error', { status: 502 });
  }
}
