// node cdp.mjs <puerto> <expresión JS>: la evalúa en la página del WebView de la app (APK de depuración) por DevTools,
// con gesto de usuario, y escribe el resultado. Antes: adb forward tcp:<puerto> localabstract:webview_devtools_remote_<pid>
const [puerto, expr] = process.argv.slice(2);
const lista = await (await fetch(`http://127.0.0.1:${puerto}/json`)).json();
const pag = lista.find((p) => p.type === 'page' && /builtalist\.com/.test(p.url)) || lista.find((p) => p.type === 'page');
if (!pag) { console.log('sin página', JSON.stringify(lista)); process.exit(1); }
const ws = new WebSocket(pag.webSocketDebuggerUrl);
await new Promise((r, f) => { ws.onopen = r; ws.onerror = f; });
const r = await new Promise((res) => {
  ws.onmessage = (m) => { const d = JSON.parse(m.data); if (d.id === 1) res(d); };
  ws.send(JSON.stringify({ id: 1, method: 'Runtime.evaluate', params: { expression: expr, awaitPromise: true, returnByValue: true, userGesture: true } }));
});
console.log(JSON.stringify(r.result && (r.result.result ? r.result.result.value : r.result), null, 1));
ws.close();
