const fs = require('fs');
const XLSX = require('xlsx');

console.log('=== PARSER V6 ===');

const CP1252 = {
  0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85,
  0x2020: 0x86, 0x2021: 0x87, 0x02C6: 0x88, 0x2030: 0x89, 0x0160: 0x8A,
  0x2039: 0x8B, 0x0152: 0x8C, 0x017D: 0x8E, 0x2018: 0x91, 0x2019: 0x92,
  0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97,
  0x02DC: 0x98, 0x2122: 0x99, 0x0161: 0x9A, 0x203A: 0x9B, 0x0153: 0x9C,
  0x017E: 0x9E, 0x0178: 0x9F
};

function tryDecodeMojibake(s) {
  const bytes = [];
  for (const ch of s) {
    const code = ch.codePointAt(0);
    if (code <= 255) {
      bytes.push(code);
    } else if (CP1252[code] !== undefined) {
      bytes.push(CP1252[code]);
    } else {
      return null;
    }
  }
  const buf = Buffer.from(bytes);
  const utf8 = buf.toString('utf8');
  if (!utf8.includes('\uFFFD') && /[а-яА-ЯёЁ]/.test(utf8)) return utf8;
  try {
    const cp = new TextDecoder('windows-1251').decode(buf);
    if (/[а-яА-ЯёЁ]/.test(cp)) return cp;
  } catch (e) {}
  return null;
}

function fixText(s) {
  if (typeof s !== 'string' || !s) return s;
  let cur = s;
  for (let i = 0; i < 2; i++) {
    const d = tryDecodeMojibake(cur);
    if (d && d !== cur) cur = d;
    else break;
  }
  cur = cur.replace(/[\u00A0-\u00FF\u0152-\u0178\u2013-\u203A\u20AC\u2122]{3,}/g, (m) => {
    const d = tryDecodeMojibake(m);
    return d && /[а-яА-ЯёЁ]/.test(d) ? d : m;
  });
  return cur;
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
  ['Motorola', 'Motorola'], ['Sony', 'Sony'], ['Meizu', 'Meizu'],
  ['ZTE', 'ZTE'], ['Nothing', 'Nothing']
];

const BAD_COMMON = [
  'плат', 'контроллер', 'bms', 'программатор', 'jcid', 'шлейф',
  'разъем', 'разъём', 'клемм', 'паяльн', 'стекл', 'пленк', 'плёнк',
  'кнопк', 'скотч', 'инструмент', 'станция', 'анализатор', 'ламп',
  'корпус', 'крышк', 'камер', 'динамик', 'speaker', 'buzzer', 'микрофон',
  'вибро', 'повербанк', 'павербанк', 'power bank', 'сзу', 'азу',
  'зарядн', 'блок питания', 'кабель', 'шнур', 'гарнитур', 'наушник',
  'bluetooth', 'колонк', 'часы', 'браслет', 'робот', 'пылесос',
  'ноутбук', 'самокат', 'чехол', 'держател', 'монопод', 'селфи'
];

const BAD_BATTERY = [
  'aa', 'aaa', '18650', '21700', 'крон', 'крона', 'пальчиков',
  'мизинчиков', 'varcore', 'gp 1000', 'робот', 'пылесос'
];

function detectCategory(low) {
  if (BAD_COMMON.some(w => low.includes(w))) return null;

  if (low.includes('акб') || low.includes('аккумулятор') || low.includes('аккумуляторная батарея')) {
    if (BAD_BATTERY.some(w => low.includes(w))) return null;
    return 'battery';
  }

  if (low.includes('дисплей')) return 'display';
  if (low.includes('модуль') && (low.includes('amoled') || low.includes('oled') || low.includes('lcd'))) {
    return 'display';
  }

  return null;
}

function detectQuality(rawName) {
  const low = rawName.toLowerCase();
  const isOrig = /ориг|original|сервис|с донора|донор|100%\s*or|\bor\b/i.test(rawName);
  if (isOrig) return 'original';

  const isBudget = /incell|\binc\b|tft|lcd|копия|копи|реплик|аналог|эконом|неориг|oled|amoled/i.test(low);
  if (isBudget) return 'budget';

  return 'unknown';
}

function cleanModel(raw) {
  return raw
    .split('+')[0]
    .split(',')[0]
    .replace(/\b(amoled|oled|lcd|tft|incell|\binc\b|ориг\w*|копия|копи|реплик\w*|аналог\w*|сервис\w*|съемн\w*|черн\w*|бел\w*|син\w*|золот\w*|серебр\w*|шт|100%\s*or|100%|\bor\b)\b/gi, ' ')
    .replace(/\s*\/\s*/g, ' / ')
    .replace(/\s+/g, ' ')
    .trim();
}

function parseName(rawName) {
  const name = fixText(rawName).trim();
  const low = name.toLowerCase();

  const category = detectCategory(low);
  if (!category) return null;

  const quality = detectQuality(name);

  let text = name
    .replace(/^\d\d-\d+\s*/, '')
    .replace(/[()]/g, ' ')
    .replace(/^(дисплейный\s+модуль|дисплей|экран|акб|аккумуляторная\s+батарея|аккумулятор|батарея)\b[\s,:\-]*(для\s+)?/i, '')
    .replace(/\s+/g, ' ')
    .trim();

  let brand = null;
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

  if (!brand) return null; // отсекаем всё без известного бренда (повербанки, HOCO и т.п.)

  model = cleanModel(model);
  if (!model || model.length < 2) return null;

  return {
    category,
    brand,
    model: model.slice(0, 80),
    quality
  };
}

const groups = new Map();
const samples = [];
let pricedRows = 0;
let acceptedRows = 0;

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
  acceptedRows++;

  if (samples.length < 15) {
    samples.push(parsed.category + ' | ' + parsed.brand + ' | ' + parsed.model + ' | ' + parsed.quality + ' | ' + price);
  }

  const key = parsed.category + '|' + parsed.brand.toLowerCase() + '|' + parsed.model.toLowerCase();
  if (!groups.has(key)) groups.set(key, []);
  groups.get(key).push({ ...parsed, price: Math.round(price * 100) / 100 });
}

const items = [];
for (const variants of groups.values()) {
  const orig = variants.filter(v => v.quality === 'original');
  const bud = variants.filter(v => v.quality === 'budget');

  let price;
  if (orig.length > 0) {
    price = Math.min(...orig.map(v => v.price));
  } else {
    price = Math.max(...variants.map(v => v.price));
  }

  let price_budget = null;
  if (bud.length > 0) {
    price_budget = Math.min(...bud.map(v => v.price));
  } else if (variants.length > 1) {
    const minPrice = Math.min(...variants.map(v => v.price));
    if (minPrice < price) price_budget = minPrice;
  }

  if (price_budget !== null && price_budget >= price) price_budget = null;

  items.push({
    category: variants[0].category,
    brand: variants[0].brand,
    model: variants[0].model,
    price: Math.round(price * 100) / 100,
    price_budget: price_budget !== null ? Math.round(price_budget * 100) / 100 : null
  });
}

console.log('PRICED ROWS:', pricedRows);
console.log('ACCEPTED ROWS:', acceptedRows);
console.log('SAMPLES:', JSON.stringify(samples));
console.log('FOUND ITEMS:', items.length);

if (items.length === 0) {
  console.log('NO ITEMS, USING DEMO');
  items.push(
    { category: 'display', brand: 'Apple', model: 'iPhone 11', price: 4500, price_budget: 3000 },
    { category: 'battery', brand: 'Apple', model: 'iPhone 11', price: 1200, price_budget: 900 }
  );
}

fs.mkdirSync('assets', { recursive: true });
fs.writeFileSync(
  'assets/prices.json',
  JSON.stringify({ version: process.env.PRICE_VERSION || String(Date.now()), items }, null, 2),
  'utf8'
);
console.log('SAVED TO assets/prices.json');
