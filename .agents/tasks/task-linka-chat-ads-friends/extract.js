const fs = require('fs');
for (const f of ['index', 'chat']) {
  const src = fs.readFileSync('Linka-Web/' + f + '.html', 'utf8');
  const m = src.match(/<script type="module">([\s\S]*?)<\/script>/);
  if (!m) { console.error(f + ': NO MODULE SCRIPT'); process.exit(1); }
  fs.writeFileSync('_chk_' + f + '.mjs', m[1]);
  console.log(f + ' extracted ' + m[1].length + ' chars');
}
