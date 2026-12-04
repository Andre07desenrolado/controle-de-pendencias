// Gera public/config.js a partir das variáveis de ambiente (roda no build da Vercel).
// Aceita os nomes criados pela integração Supabase ↔ Vercel e os nomes antigos (anon).
import { writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const env = process.env;
const pick = (...names) => names.map(n => env[n]).find(v => v && v.trim())?.trim() || '';

const url = pick('SUPABASE_URL', 'NEXT_PUBLIC_SUPABASE_URL');
const key = pick(
  'SUPABASE_PUBLISHABLE_KEY', 'NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY',
  'SUPABASE_ANON_KEY', 'NEXT_PUBLIC_SUPABASE_ANON_KEY'
);

// Nunca publicar uma chave secreta no navegador.
function chaveSecreta(k) {
  if (k.startsWith('sb_secret_')) return true;
  const parts = k.split('.');
  if (parts.length === 3) {
    try {
      const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
      return payload.role === 'service_role';
    } catch { return false; }
  }
  return false;
}
if (key && chaveSecreta(key)) {
  console.error('\n✖ A chave configurada é SECRETA (service_role / sb_secret_). Use a chave publishable (ou anon).\n');
  process.exit(1);
}
if (url && !/^https?:\/\/[^\s]+$/.test(url)) {
  console.error('\n✖ SUPABASE_URL inválida: ' + url + '\n');
  process.exit(1);
}

const destino = fileURLToPath(new URL('../public/config.js', import.meta.url));
writeFileSync(destino,
  '// Gerado automaticamente por scripts/gerar-config.mjs — não edite à mão.\n' +
  'window.APP_CONFIG = ' + JSON.stringify({ supabaseUrl: url, supabaseKey: key }, null, 2) + ';\n');

if (!url || !key) {
  console.warn('⚠ SUPABASE_URL e/ou a chave publishable não foram definidas. O site vai abrir com as instruções de configuração.');
} else {
  console.log('✔ public/config.js gerado para ' + url);
}
