const fs = require('fs');
const XLSX = require('xlsx');

console.log('=== PARSER V10 ===');

const CP1252_MAP = {
  0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85,
  0x2020: 0x86, 0x2021: 0x87, 0x02C6: 0x88, 0x2030: 0x89, 0x0160: 0x8A,
  0x2039: 0x8B, 0x0152: 0x8C, 0x017D: 0x8E, 0x2018: 0x91, 0x2019: 0x92,
  0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97,
  0x02DC: 0x98, 0x2122: 0x99, 0x0161: 0x9A, 0x203A: 0x9B, 0x0153: 0x9C,
  0x017E: 0x9E, 0x0178: 0x9F
};

function charToByte(ch) {
  if (!ch) return -1;
  const cp = ch.codePointAt(0);
  if (cp <= 255) return cp;
  if (CP1252_MAP[cp] !== undefined) return CP1252_MAP[cp];
  return -1;
}

function fixText(s) {
  if (typeof s !== 'string' || !s) return '';
  let out = '';
  let i = 0;

  while (i < s.length) {
    const ch = s[i];
    const cp = ch.codePointAt(0);

    if ((cp === 0xD0 || cp === 0xD1) && i + 1 < s.length) {
      const next = s[i + 1];
      const nextCp = next.codePointAt(0);

      if (nextCp === 0xFFFD || nextCp === 0x25AF) {
        out += (cp === 0xD1) ? 'р' : 'Р';
        i += 2;
        continue;
      }
      if (next === ',') {
        out += (cp === 0xD0) ? 'и' : 'ш';
        i += 2;
        continue;
      }

      const b2 = charToByte(next);
      if (b2 >= 0x80 && b2 <= 0xBF) {
        const code = ((cp & 0x1F) << 6) | (b2 & 0x3F);
        out += String.fromCharCode(code);
        i += 2;
        continue;
      }
    }

    if (cp >= 0x00C0 && cp <= 0x00FF && !/[а-яА-ЯёЁ]/.test(s)) {
      try {
        const dec = new TextDecoder('windows-1251').decode(Buffer.from([cp]));
        if (dec && /[а-яА-ЯёЁ]/.test(dec)) {
          out += dec;
          i++;
          continue;
        }
      } catch (e) {}
    }

    if (cp === 0xFFFD || cp === 0x25AF || cp === 0x00A4 || (cp < 32 && cp !== 9 && cp !== 10 && cp !== 13)) {
      i++;
      continue;
    }

    out += ch;
    i++;
  }

  return out.replace(/[ÐÑðñ]/g, '');
}

function sanitizeModel(str) {
  return str
    .replace(/[ÐÑðñ]/g, '')
    .replace(/\bLi\d+[A-Za-z0-9]+\b/gi, ' ')
    .replace(/[^A-Za-zА-Яа-яЁё0-9\s\/+\-]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function normalizeModel(str) {
  let s = str;
  s = s.replace(
    /\s*\/\s*(iPhone|Samsung|Galaxy|Xiaomi|Redmi|Honor|Huawei|Realme|OPPO|Vivo|Tecno|Infinix|Apple|Google|Pixel|OnePlus|Nokia|Motorola|Sony|Meizu|ZTE|Nothing)\s+/gi,
    ' / '
  );
  s = s.replace(/\s*\/\s*/g, ' / ');
  s = s.replace(/\s+/g, ' ').trim();

  const parts = s.split(' / ').map(p => p.trim()).filter(Boolean);
  const unique = [];
  for (const p of parts) {
    if (!unique.some(u => u.toLowerCase() === p.toLowerCase())) unique.push(p);
  }
  return unique.join(' / ');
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

function detectVariant(rawName) {
  const low = rawName.toLowerCase();

  if (/ориг|ор[^а-яёa-z0-9]{0,2}г|original|сервис|с\s+донора|донор|100%\s*or/i.test(rawName)) {
    return { label: 'Оригинал / Сервисный', is_budget: false, rank: 0 };
  }

  if (/amoled|oled/i.test(low)) {
    return { label: 'Аналог (OLED/AMOLED)', is_budget: true, rank: 1 };
  }
  if (/incell|in-cell/i.test(low) || /(^|[^a-zа-яё0-9])inc([^a-zа-яё0-9]|$)/i.test(low)) {
    return { label: 'Аналог (INCELL)', is_budget: true, rank: 2 };
  }
  if (/tft/i.test(low)) {
    return { label: 'Аналог (TFT)', is_budget: true, rank: 3 };
  }
  if (/lcd/i.test(low)) {
    return { label: 'Аналог (LCD)', is_budget: true, rank: 4 };
  }
  if (/копи|реплик|аналог|эконом|неориг/i.test(rawName)) {
    return { label: 'Аналог', is_budget: true, rank: 5 };
  }

  return { label: 'Аналог (стандарт)', is_budget: true, rank: 5 };
}

const CLEAN_WORDS = /(?<![\p{L}\p{N}])(?:amoled|oled|lcd|tft|incell|inc|ориг[а-яё]*|ор[^а-яёa-z0-9]{0,2}г|копи[а-яё]*|реплик[а-яё]*|аналог[а-яё]*|сервис[а-яё]*|съемн[а-яё]*|съёмн[а-яё]*|рамк[а-яё]*|тачскрин[а-яё]*|черн[а-яё]*|бел[а-яё]*|син[а-яё]*|красн[а-яё]*|зелен[а-яё]*|золот[а-яё]*|серебр[а-яё]*|сер[ыо][а-яё]*|графит[а-яё]*|титан[а-яё]*|фиолетов[а-яё]*|розов[а-яё]*|желт[а-яё]*|оранж[а-яё]*|голуб[а-яё]*|бирюзов[а-яё]*|бордов[а-яё]*|пурпурн[а-яё]*|black|white|blue|gold|silver|gray|grey|green|red|purple|pink|yellow|original|oem|copy|шт|100%\s*or|100%|or)(?![\p{L}\p{N}])/giu;

function stripExtras(s) {
  return s
    .replace(/\s+\+\s+.*$/i, ' ')
    .replace(/\s*\+\s*(?=(рамк|тачскрин|стекл|камер|шлейф|кнопк|акб|блок|комплект))/i, ' ');
}

function cleanModel(raw) {
  let s = stripExtras(raw.split(',')[0]);
  s = s.replace(CLEAN_WORDS, ' ');
  s = sanitizeModel(s);
  s = normalizeModel(s);
  return s;
}

function parseName(rawName) {
  const name = fixText(rawName).trim();
  const low = name.toLowerCase();

  const category = detectCategory(low);
  if (!category) return null;

  const variant = detectVariant(name);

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

  if (!brand) return null;

  model = cleanModel(model);
  if (!model || model.length < 2) return null;

  return {
    category,
    brand,
    model: model.slice(0, 80),
    variant_label: variant.label,
    is_budget: variant.is_budget,
    rank: variant.rank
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
    samples.push(
      parsed.category + ' | ' + parsed.brand + ' | ' + parsed.model + ' | ' + parsed.variant_label + ' | ' + price
    );
  }

  const key = parsed.category + '|' + parsed.brand.toLowerCase() + '|' + parsed.model.toLowerCase();
  if (!groups.has(key)) groups.set(key, []);
  groups.get(key).push({ ...parsed, price: Math.round(price * 100) / 100 });
}

const items = [];

for (const variants of groups.values()) {
  const dedupMap = new Map();
  for (const v of variants) {
    const k = v.variant_label + '|' + v.price;
    if (!dedupMap.has(k)) {
      dedupMap.set(k, {
        label: v.variant_label,
        price: v.price,
        is_budget: v.is_budget,
        rank: v.rank
      });
    }
  }

  let list = Array.from(dedupMap.values());

  // Защита: если «оригинал» дешевле любого аналога — считаем его аналогом
  const budgetPrices = list.filter(v => v.is_budget).map(v => v.price);
  if (budgetPrices.length > 0) {
    const minBudget = Math.min(...budgetPrices);
    for (const v of list) {
      if (!v.is_budget && v.price < minBudget) {
        v.is_budget = true;
        v.label = 'Аналог (стандарт)';
        v.rank = 5;
      }
    }
  }

  // Оригиналы: сначала самые дорогие (обычно это реальный оригинал/сервис)
  const origs = list
    .filter(v => !v.is_budget)
    .sort((a, b) => b.price - a.price)
    .slice(0, 2);

  // Аналоги: OLED/AMOLED -> INCELL -> TFT -> LCD -> стандарт, внутри группы по цене
  const buds = list
    .filter(v => v.is_budget)
    .sort((a, b) => {
      const ra = a.rank ?? 5;
      const rb = b.rank ?? 5;
      if (ra !== rb) return ra - rb;
      return a.price - b.price;
    })
    .slice(0, 20);

  list = [...origs, ...buds].map(v => ({
    label: v.label,
    price: v.price,
    is_budget: v.is_budget
  }));

  if (list.length === 0) continue;

  const defaultPrice = list[0].price;

  items.push({
    category: variants[0].category,
    brand: variants[0].brand,
    model: variants[0].model,
    price: defaultPrice,
    variants: list
  });
}

console.log('PRICED ROWS:', pricedRows);
console.log('ACCEPTED ROWS:', acceptedRows);
console.log('SAMPLES:', JSON.stringify(samples));
console.log('FOUND ITEMS:', items.length);

if (items.length === 0) {
  console.log('NO ITEMS, USING DEMO');
  items.push(
    {
      category: 'display',
      brand: 'Apple',
      model: 'iPhone 11',
      price: 4500,
      variants: [
        { label: 'Оригинал / Сервисный', price: 4500, is_budget: false },
        { label: 'Аналог (OLED/AMOLED)', price: 3000, is_budget: true },
        { label: 'Аналог (INCELL)', price: 1800, is_budget: true }
      ]
    },
    {
      category: 'battery',
      brand: 'Apple',
      model: 'iPhone 11',
      price: 1200,
      variants: [
        { label: 'Оригинал / Сервисный', price: 1200, is_budget: false }
      ]
    }
  );
}

fs.mkdirSync('assets', { recursive: true });
fs.writeFileSync(
  'assets/prices.json',
  JSON.stringify({ version: process.env.PRICE_VERSION || String(Date.now()), items }, null, 2),
  'utf8'
);
console.log('SAVED TO assets/prices.json');
