const fs = require('fs');
const XLSX = require('xlsx');

console.log('=== PARSER V5 ===');

const CP1252 = {
  0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85,
  0x2020: 0x86, 0x2021: 0x87, 0x02C6: 0x88, 0x2030: 0x89, 0x0160: 0x8A,
  0x2039: 0x8B, 0x0152: 0x8C, 0x017D: 0x8E, 0x2018: 0x91, 0x2019: 0x92,
  0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97,
  0x02DC: 0x98, 0x2122: 0x99, 0x0161: 0x9A, 0x203A: 0x9B, 0x0153: 0x9C,
  0x017E: 0x9E, 0x0178: 0x9F
};

function fixText(s) {
  if (typeof s !== 'string') return s;
  if (!/[^\x00-\x7F]/.test(s)) return s;

  const bytes = [];
  for (let i = 0; i < s.length; i++) {
    const code = s.charCodeAt(i);
    if (code <= 255) {
      bytes.push(code);
    } else if (CP1252[code] !== undefined) {
      bytes.push(CP1252[code]);
    } else {
      return s;
    }
  }

  const buf = Buffer.from(bytes);
  const utf8 = buf.toString('utf8');
  if (!utf8.includes('\uFFFD') && /[а-яА-ЯёЁ]/.test(utf8)) return utf8;

  try {
    const cp = new TextDecoder('windows-1251').decode(buf);
    if (/[а-яА-ЯёЁ]/.test(cp)) return cp;
  } catch (e) {}

  return s;
}

const files = fs.readdirSync('.');
const file = files.find(f => /\.(xls|xlsx)$/i.test(f) && !f.startsWith('~$') && !f.startsWith('.'));
if (!file) {
  console.log('NO EXCEL FILE');
  process.exit(0);
}
console.log('FILE:', file);

const wb = XLSX.readFile(file);
const sheet = wb.Sheets[wb.SheetNames[0]];
const rows = XLSX.utils.sheet_to_json(sheet, { header: 1, raw: true, defval: null });
console.log('ROWS:', rows.length);

let priceCol = -1;
for (let r = 0; r < Math.min(25, rows.length); r++) {
  const row = rows[r] || [];
  for (let c = 0; c < row.length; c++) {
    const s = fixText(String(row[c] || '')).toLowerCase();
    if (s.includes('оптов')) {
      priceCol = c;
      console.log('OPT COL:', c, 'ROW:', r);
    }
  }
}
if (priceCol < 0) {
  for (let r = 0; r < Math.min(25, rows.length); r++) {
    const row = rows[r] || [];
    for (let c = 0; c < row.length; c++) {
      const s = fixText(String(row[c] || '')).toLowerCase();
      if (s.includes('рознич')) {
        priceCol = c;
        console.log('RETAIL COL:', c, 'ROW:', r);
      }
    }
  }
}
if (priceCol < 0) {
  console.log('PRICE COL NOT FOUND');
  process.exit(0);
}

function toNum(v) {
  if (v === null || v === undefined) return 0;
  if (typeof v === 'number') return v;
  const s = String(v).replace(/\u00a0/g, '').replace(/\s/g, '').replace(',', '.').replace(/[^0-9.]/g, '');
  const n = parseFloat(s);
  return isNaN(n) ? 0 : n;
}

const BRANDS = [
  ['Huawei Honor', 'Honor'], ['Honor', 'Honor'], ['Huawei', 'Huawei'],
  ['Apple', 'Apple'], ['iPhone', 'Apple'],
  ['Samsung', 'Samsung'], ['Galaxy', 'Samsung'],
  ['Xiaomi', 'Xiaomi'], ['Redmi', 'Xiaomi'], ['POCO', 'Xiaomi'],
  ['Realme', 'Realme'], ['OPPO', 'OPPO'], ['Vivo', 'Vivo'],
  ['OnePlus', 'OnePlus'], ['Google Pixel', 'Google'], ['Pixel', 'Google'],
  ['Tecno', 'Tecno'], ['Infinix', 'Infinix'], ['Nokia', 'Nokia'],
  ['Motorola', 'Motorola'], ['Sony', 'Sony'], ['Meizu', 'Meizu']
];

const BAD = [
  'плат', 'контроллер', 'bms', 'программатор', 'jcid', 'шлейф',
  'разъем', 'разъём', 'клемм', 'паяльн', 'стекл', 'пленк', 'плёнк',
  'кнопк', 'скотч', 'инструмент', 'станция', 'анализатор', 'ламп', 'корпус', 'крышк'
];

function parseName(rawName) {
  const name = fixText(rawName).trim();
  const low = name.toLowerCase();
  if (BAD.some(w => low.includes(w))) return null;

  let cat = null;
  if (low.includes('акб') || low.includes('аккумулятор') || low.includes('батаре')) {
    cat = 'battery';
  } else if (
    low.includes('дисплей') ||
    low.includes('экран') ||
    (low.includes('модуль') && (low.includes('amoled') || low.includes('oled') || low.includes('lcd')))
  ) {
    cat = 'display';
  }
  if (!cat) return null;

  let text = name
    .replace(/^\d\d-\d+\s*/, '')
    .replace(/^(дисплейный\s+модуль|дисплей|экран|акб|аккумуляторная\s+батарея|аккумулятор|батарея)\b[\s,:\-]*(для\s+)?/i, '')
    .trim();

  // Убираем всё в скобках и хвост после закрывающей скобки (там обычно заметки/кодировка)
  text = text.replace(/\([^)]*\)/g, ' ').replace(/\).*$/, ' ').trim();

  let brand = fixText('Другие');
  let model = text;

  for (const [alias, b] of BRANDS) {
    const re = new RegExp('(?<![a-zа-я0-9])' + alias.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '(?![a-zа-я0-9])', 'i');
    const m = re.exec(text);
    if (m) {
      brand = b;
      model = (['iphone', 'galaxy', 'pixel'].includes(alias.toLowerCase()))
        ? text.slice(m.index)
        : text.slice(m.index + m[0].length);
      break;
    }
  }

  model = model
    .split('+')[0]
    .split(',')[0]
    .replace(/\b(amoled|oled|lcd|tft|inc|incell|ориг\w*|копия|сервис\w*|черн\w*|бел\w*|син\w*|золот\w*|серебр\w*|шт)\b/gi, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  if (!model) model = 'Без модели';

  return { category: cat, brand, model: model.slice(0, 80) };
}

const map = new Map();
const samples = [];
let pricedRows = 0;

for (let r = 0; r < rows.length; r++) {
  const row = rows[r] || [];
  const price = toNum(row[priceCol]);
  if (price <= 0) continue;
  pricedRows++;

  let name = '';
  for (let c = 0; c < priceCol && c < row.length; c++) {
    const v = row[c];
    if (typeof v === 'string') {
      const t = fixText(v.trim());
      if (t.length > name.length && !/^\d[\d\-\s]+$/.test(t)) {
        name = t;
      }
    }
  }
  if (name.length < 5) continue;

  const parsed = parseName(name);
  if (!parsed) continue;

  if (samples.length < 15) {
    samples.push(parsed.category + ' | ' + parsed.brand + ' | ' + parsed.model + ' | ' + price);
  }

  const key = parsed.category + '|' + parsed.brand.toLowerCase() + '|' + parsed.model.toLowerCase();
  if (!map.has(key) || price < map.get(key).price) {
    map.set(key, { ...parsed, price: Math.round(price * 100) / 100 });
  }
}

console.log('PRICED ROWS:', pricedRows);
console.log('SAMPLES:', JSON.stringify(samples));
console.log('FOUND ITEMS:', map.size);

let items = Array.from(map.values());
if (items.length === 0) {
  console.log('NO ITEMS, USING DEMO');
  items = [
    { category: 'display', brand: 'Apple', model: 'iPhone 11', price: 4500 },
    { category: 'battery', brand: 'Apple', model: 'iPhone 11', price: 1200 }
  ];
}

fs.mkdirSync('assets', { recursive: true });
fs.writeFileSync(
  'assets/prices.json',
  JSON.stringify({ version: process.env.PRICE_VERSION || String(Date.now()), items }, null, 2),
  'utf8'
);
console.log('SAVED TO assets/prices.json');
