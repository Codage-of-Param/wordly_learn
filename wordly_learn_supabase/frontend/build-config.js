const fs = require('fs');

const url = process.env.SUPABASE_URL || '';
const anonKey = process.env.SUPABASE_ANON_KEY || 'sb_publishable_xImWRFzuqtVYFMrXW17spw_gVSVZYEN';

if (!url || !anonKey) {
  console.warn('Warning: SUPABASE_URL or SUPABASE_ANON_KEY is not set. config.js will have empty values.');
}

const content = `window.WORDLY_SUPABASE_CONFIG = {\n  url: ${JSON.stringify(url)},\n  anonKey: ${JSON.stringify(anonKey)}\n};\n`;
fs.writeFileSync('config.js', content, 'utf8');
console.log('Generated config.js successfully.');
