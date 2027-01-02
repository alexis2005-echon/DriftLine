// NET-06 the same rules as scripts/net/net_names.gd.
export function isBlocked(name, blocked) {
  let flat = name.toLowerCase().replaceAll(' ', '');
  for (const [a, b] of [['0', 'o'], ['1', 'i'], ['3', 'e'], ['4', 'a'], ['5', 's'], ['7', 't'], ['$', 's'], ['@', 'a']]) flat = flat.replaceAll(a, b);
  return blocked.some((w) => flat.includes(w));
}

export function clean(raw, tag, blocked) {
  let out = '';
  for (const ch of String(raw ?? '').trim()) if (/[A-Za-z0-9 ]/.test(ch)) out += ch;
  while (out.includes('  ')) out = out.replaceAll('  ', ' ');
  out = out.trim();
  if (out.length > 12) out = out.slice(0, 12).trim();
  const t = String(((tag % 10000) + 10000) % 10000).padStart(4, '0');
  if (out.replaceAll(' ', '').length < 3 || isBlocked(out, blocked)) out = 'Driver';
  return `${out} ${t}`;
}

export function makeCode(rand, chars, length) {
  let out = '';
  for (let i = 0; i < length; i++) out += chars[Math.floor(rand() * chars.length)];
  return out;
}

export function cleanCode(raw, chars, length) {
  let out = '';
  for (const ch of String(raw ?? '').toUpperCase()) if (chars.includes(ch)) out += ch;
  return out.length === length ? out : '';
}
