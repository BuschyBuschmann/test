// Mini-Gateway des lokalen Docker-Stacks (up_docker.sh): ersetzt Kong. NUR LOKAL.
// Leitet /auth/v1/, /rest/v1/ und /storage/v1/ weiter (Praefix entfernt, Pfad sonst unveraendert, auch "..").
// Wie die Kong-Vorlage der Supabase-CLI: fehlt "Authorization", gilt der Wert aus "apikey" (bei den lokalen
// JWT-Schluesseln als Bearer). Keine Schluesselpruefung am Gateway (auch die CLI-Vorlage prueft dort nicht).
const http = require('http');
const routes = [
  ['/auth/v1/', 'auth', 9999],
  ['/rest/v1/', 'rest', 3000],
  ['/storage/v1/', 'storage', 5000],
];
http.createServer((req, res) => {
  const route = routes.find(([prefix]) => req.url.startsWith(prefix));
  if (!route) {
    res.writeHead(404, { 'content-type': 'application/json' });
    res.end('{"message":"no Route matched with those values"}');
    return;
  }
  const [prefix, host, port] = route;
  const headers = { ...req.headers };
  if (!headers.authorization && headers.apikey) headers.authorization = `Bearer ${headers.apikey}`;
  headers['x-forwarded-host'] = req.headers.host || '';
  headers['x-forwarded-proto'] = 'http';
  const up = http.request(
    { host, port, method: req.method, path: '/' + req.url.slice(prefix.length), headers, family: 4 },
    (answer) => {
      res.writeHead(answer.statusCode, answer.headers);
      // Bricht der Dienst mitten in der Antwort ab, die Verbindung zum Client schliessen: Er soll den Abbruch sehen und nicht
      // haengen (pipe beendet res dann nicht).
      answer.on('error', () => res.destroy());
      answer.on('close', () => { if (!answer.complete) res.destroy(); });
      answer.pipe(res);
    },
  );
  up.on('error', (e) => {
    if (res.headersSent) { res.destroy(); return; }
    res.writeHead(502, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ message: 'gateway: ' + e.code }));
  });
  res.on('close', () => { if (!res.writableFinished) up.destroy(); });   // Client weg: Anfrage an den Dienst beenden
  req.pipe(up);
}).listen(8000, '0.0.0.0');
