const fs = require('fs');
const path = require('path');
const XLSX = require('xlsx');

console.log('=== PARSER V19 ===');

const INCLUDE_TABLETS = true;

const SECTIONS = {
  'ДИСПЛЕИ': 'display',
  'БАТАРЕИ ОРИГИНАЛЬНЫЕ': 'battery',
  'АККУМУЛЯТОРНЫЕ БАТАРЕИ': 'battery',
};

const BRANDS = [
  [/^(Huawei\s+)?Honor\b/i, 'Honor'], [/^Huawei\b/i, 'Huawei'],
  [/^(Apple\s+)?iPhone\b/i, 'Apple'], [/^Samsung\b/i, 'Samsung'],
  [/^(Xiaomi|Redmi|Poco)\b/i, 'Xiaomi'], [/^Realme\b/i, 'Realme'],
  [/^OPPO\b/i, 'OPPO'], [/^Vivo\b/i, 'Vivo'], [/^OnePlus\b/i, 'OnePlus'],
  [/^(Google\s+)?Pixel\b/i, 'Google'], [/^Google\b/i, 'Google'],
  [/^Tecno\b/i, 'Tecno'], [/^Infinix\b/i, 'Infinix'], [/^Itel\b/i, 'Itel'],
  [/^Nokia\b/i, 'Nokia'], [/^Motorola\b/i, 'Motorola'], [/^Sony\b/i, 'Sony'],
  [/^Meizu\b/i, 'Meizu'], [/^ZTE\b/i, 'ZTE'], [/^Nothing\b/i, 'Nothing'],
];

const COLORS = /\b(черн[а-яё]*|бел[а-яё]*|син[а-яё]*|красн[а-яё]*|зелен[а-яё]*|золот[а-яё]*|серебр[а-яё]*|сер[ыо][а-яё]*|графит[а-яё]*|титан[а-яё]*|фиолетов[а-яё]*|розов[а-яё]*|желт[а-яё]*|оранж[а-яё]*|голуб[а-яё]*|бирюзов[а-яё]*|бордов[а-яё]*|пурпурн[а-яё]*|оникс[а-яё]*|black|white|blue|red|green|gold|silver|gray|grey|purple|pink|yellow|orange|titanium|graphite)\b/gi;

const TAIL = /\s+(\+|с рамкой|в рамке|тачскрин|премиум|усиленн|ориг|VoltPack|Zevo|JCID|JC\b|Pisen|Hi-Copy|GENUINE|AAA?\b|OLED|AMOLED|In-?Cell|TFT|LCD|\d{3,5}\s?mAh|широкий|узкий|обратная).*$/i;

const PART_CODE = /^(BL-?[A-Z0-9]+|B[MNP][A-Z0-9]{1,4}|BLP[A-Z0-9]+|HB[A-Z0-9]{5,}|Li\d{4}\w+|EB-\w+|SCUD\S*|HQ-\S+|WT-\S+|\d{6}-\d{4,5}|A\d{4})$/;
const SAMSUNG_CODE = /\b(?:SM-)?([AGJMNSTXFEP]\d{3}[A-Z]{0,2}|i\d{4})\b/g;
const BATTERY_CODE = /\b(HB[A-Z0-9]{2,}(-[A-Z0-9]+)?\+?|HWBAS\d|B[LPV]-?[A-Z0-9]{2,3}|BV-\w+|(HE|HQ|LC|CN|WT|BA)\d{3}|P6[56]0|BT\d{2}[A-Z]?|BU\d{2}|BR\d{2})(?![\w-])/g;
const GALAXY_NAME = /^(A\d{1,2}[se]?|J\d|M\d{2}|S\d{1,2}e?|S I{2,3}|Note|Z (Flip|Fold)\d?|Ace|Alpha|Core|Grand|Mega|Premier|Star|Y)(\s|$)/i;

const priceDate = (f) => {
  const m = f.match(/(\d{2})\.(\d{2})\.(\d{4})/);
  return m ? `${m[3]}${m[2]}${m[1]}` : '';
};

const files = ['.', 'price']
  .filter((d) => fs.existsSync(d))
  .flatMap((d) => fs.readdirSync(d).map((f) => path.join(d, f)))
  .filter((f) => /\.xlsx?$/i.test(f) && !path.basename(f).startsWith('~$'))
  .sort((a, b) => priceDate(b).localeCompare(priceDate(a)));

function fail(msg) {
  console.error('ОШИБКА:', msg);
  process.exit(1);
}
if (!files.length) fail('Excel-файл не найден');
console.log('FILE:', files[0]);

const wb = XLSX.readFile(files[0]);
const rows = XLSX.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]], { header: 1, defval: null });

let nameCol = -1;
let priceCol = -1;
for (const row of rows.slice(0, 25)) {
  (row || []).forEach((v, c) => {
    const s = String(v || '').toLowerCase();
    if (s.includes('номенклатура')) nameCol = c;
    if (s.includes('оптов')) priceCol = c;
  });
}
if (nameCol < 0 || priceCol < 0) fail('Не найдены колонки названия и оптовой цены');

const toNum = (v) =>
  typeof v === 'number' ? v : parseFloat(String(v || '').replace(/\s/g, '').replace(',', '.')) || 0;

const source = [];
const rejected = [];
let section = null;

for (const row of rows) {
  const name = String((row || [])[nameCol] || '').replace(/\s+/g, ' ').trim();
  if (!name) continue;
  const price = toNum(row[priceCol]);

  if (price <= 0) {
    const upper = name.toUpperCase();
    if (SECTIONS[upper]) section = SECTIONS[upper];
    else if (/^ДИСПЛЕИ\b/.test(upper)) section = 'display';
    else if (/^(БАТАРЕИ\s+ОРИГИНАЛЬНЫЕ|АККУМУЛЯТОРНЫЕ\s+БАТАРЕИ)\b/.test(upper)) section = 'battery';
    else section = null;
    continue;
  }

  if (!section) continue;

  const prefix = section === 'display'
    ? /^(Дисплей(ный)?(\s+модуль)?|Экран)\s+/i
    : /^(АКБ|Аккумулятор(ная)?(\s+батарея)?)\s+/i;

  if (!prefix.test(name) || /\d+\s*pin\b/i.test(name)) {
    rejected.push(`не товар раздела | ${name}`);
    continue;
  }

  source.push({
    category: section,
    name,
    price,
    body: name.replace(prefix, '').replace(/,\s*шт\.?$/i, ''),
  });
}

function samsungNames(body) {
  const m = body.match(/Gala[xg]y\s+([^()+]+)/i);
  if (!m) return [];
  const out = [];
  let prev = '';

  for (let seg of m[1].replace(TAIL, '').split('/')) {
    seg = seg
      .replace(/Gala[xg]y\s*/i, '')
      .replace(COLORS, ' ')
      .replace(/["'”]/g, '')
      .replace(/\b(Wi-?Fi|LTE|DS|Duos)\b/gi, '')
      .replace(/\s+/g, ' ')
      .trim();

    if (!seg || (PART_CODE.test(seg) && !/^[AMS]\d{2}$/.test(seg))) continue;
    if (/^[45]G$/i.test(seg)) {
      if (!prev) continue;
      seg = `${prev.replace(/\s[45]G$/i, '')} ${seg}`;
    }
    seg = seg.replace(/^j(?=\d)/, 'J').replace(/^(A\d+)S\b/, '$1s');
    if (!GALAXY_NAME.test(seg) || /^S6 lite/i.test(seg)) continue;
    prev = seg;
    if (!/^(A[3-9]|J\d)( Prime| Plus)?( 20\d\d)/.test(seg)) {
      seg = seg.replace(/\s20\d\d\b/, '');
    }
    out.push(`Galaxy ${seg.trim()}`);
  }
  return out;
}

const codeMap = new Map();
for (const s of source) {
  if (!/^Samsung\b/i.test(s.body)) continue;
  const names = samsungNames(s.body);
  const codes = [...s.body.matchAll(SAMSUNG_CODE)].map((m) => m[1]);
  if (names.length === 1) codes.forEach((c) => codeMap.set(c, names[0]));
  else if (names.length === codes.length) codes.forEach((c, i) => codeMap.set(c, names[i]));
}

function modelPart(s) {
  if (s.category === 'display') return s.body.split('+')[0].replace(TAIL, '');
  const m = s.body.match(/^([^(]*)(?:\((.*?)\))?/);
  const head = m[1].replace(TAIL, '').trim();
  const words = head.split(/[\s/]+/);
  const onlyCodes = words.slice(1).every((w) => PART_CODE.test(w));
  if (onlyCodes && m[2]) return `${words[0]} ${m[2]}`;
  return head.split(' ').filter((w) => !PART_CODE.test(w)).join(' ');
}

function phoneModels(s) {
  if (/^Samsung\b/i.test(s.body)) {
    let names = samsungNames(s.body);
    if (!names.length) {
      names = [...s.body.matchAll(SAMSUNG_CODE)].map((m) => codeMap.get(m[1])).filter(Boolean);
    }
    return names.map((model) => ({ brand: 'Samsung', model }));
  }

  let text = modelPart(s);

  text = text
    .replace(COLORS, ' ')
    .replace(/\bHnor\b/gi, 'Honor')
    .replace(/\bRedmi\b/gi, 'Redmi')
    .replace(/\((?!\d[a-z]?\))[^()]*\)?/g, ' ')
    .replace(/\b(Wi-?Fi|LTE)\b/gi, ' ')
    .replace(/\b\d{1,2}\.\d{1,2}["'”]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();

  const first = BRANDS.find(([re]) => re.test(text));
  if (!first) return [];

  const out = [];
  let brand = first[1];
  let prev = '';

  for (let seg of text.split(/[\/\\]/)) {
    seg = seg
      .replace(BATTERY_CODE, ' ')
      .replace(/тех\.?\s*упак/gi, ' ')
      .replace(COLORS, ' ')
      .replace(/\s+/g, ' ')
      .trim();

    if (!seg || (PART_CODE.test(seg) && !/^A\d{1,3}$/.test(seg))) continue;

    const found = BRANDS.find(([re]) => re.test(seg));
    if (found) {
      if (found[1] !== brand) prev = '';
      brand = found[1];
    } else if (/^(Nova|Mate|P Smart|Enjoy)\b/i.test(seg)) brand = 'Huawei';
    else if (/^Narzo\b/i.test(seg)) brand = 'Realme';

    seg = seg
      .replace(/^Huawei\s+(?=Honor\b)/i, '')
      .replace(/^(Huawei|Realme|OPPO|Vivo|OnePlus|Tecno|Infinix|Itel|Nokia|Motorola|Sony|Meizu|ZTE|Nothing|Apple)\s+/i, '')
      .replace(/^Google\s+/i, '')
      .trim();

    const inner = BRANDS.find(([re]) => re.test(seg));
    if (inner && inner[1] !== brand) brand = inner[1];

    seg = seg.replace(/^(Realme|Nokia)\s+/i, '');
    if (brand === 'Sony') seg = seg.replace(/\b([CDEFGHI]\d{4}|M35h)\b/g, '').trim();
    if (!seg) continue;

    if (brand === 'Xiaomi') seg = seg.replace(/^Xiaomi\s+(?=(Redmi|Poco|Mi)\b)/i, '');
    if (!INCLUDE_TABLETS && isTablet(prev) && /^(\d|Pro|Plus)/i.test(seg)) continue;

    if (/^[45]G$/i.test(seg)) {
      if (!prev) continue;
      seg = `${prev.replace(/\s[45]G$/i, '')} ${seg}`;
    } else if (/^(Pro|Plus|Max|Lite|Ultra)\b/i.test(seg)) {
      if (!prev) continue;
      seg = `${prev.replace(/(\s(Pro|Plus|Max|Lite|Ultra|[45]G))+$/i, '')} ${seg}`;
    } else if (brand === 'Xiaomi' && (/^(Note|K\d)/i.test(seg) || (/^Redmi\b/i.test(prev) && /^(A\d|\d)/i.test(seg)) || /^A3 Pro/i.test(seg))) {
      seg = `Redmi ${seg}`;
    } else if (/^Poco\b/i.test(prev) && /^([CFMX]\d)/i.test(seg)) {
      seg = `Poco ${seg}`;
    } else if (/^(\d|Go\b)/i.test(seg) && brand !== 'Xiaomi' && brand !== 'Realme') {
      const family = prev.match(/^(Pova|Spark|Camon|Hot|Note|Smart|Pixel|Nord|Nova)\b/i);
      if (family) seg = `${family[1]} ${seg}`;
    }

    if (/^Nova\b/i.test(prev) && /^Y\d/i.test(seg)) seg = `Nova ${seg}`;
    prev = seg;

    if (brand === 'Honor' && /^(P\d|Y\d|Mate|Nova|P Smart|Ascend)/i.test(seg)) brand = 'Huawei';
    if (brand === 'Huawei' && /^X\d/i.test(seg)) brand = 'Honor';
    if (brand === 'Huawei' && /^([MT]\d|Wiko)/i.test(seg)) continue;
    if (brand === 'Honor' && /^X\d/i.test(seg)) seg = `Honor ${seg}`;
    if (/^\d/.test(seg) && brand !== 'Apple') seg = `${brand} ${seg}`;

    let model = brand === 'Apple' && !/^iPhone/i.test(seg) ? `iPhone ${seg}` : seg;
    model = model.replace(/["'”]/g, '').replace(/\s+/g, ' ').trim();
    model = model.replace(/^(\S+)\s+\1\b/i, '$1');

    if (/^Xiaomi (\d{4}[A-Z0-9]{3,}|BR50)$/i.test(model)) continue;
    if (!/\d|iPhone X|Nord/i.test(model) && model.split(' ').length < 2) continue;

    // Убираем дублирование бренда в начале модели: "Honor 9X" -> "9X"
    const bPrefix = new RegExp('^' + brand.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '\\s+', 'i');
    if (bPrefix.test(model)) model = model.replace(bPrefix, '').trim();
    if (!model) continue;

    out.push({ brand, model });
  }

  return out;
}

const isAccessory = (m) => /\b(Watch|AirPods|Band|Buds|Charge)\b/i.test(m);
const isTablet = (m) => /(\bTab\b|Pad\b|Megapad)/i.test(m);

function variant(s) {
  const hasFrame = s.category === 'display' && /рамк|частью\s+корпуса|с\s+корпусом/i.test(s.name);
  const frameSuffix = hasFrame ? ', в рамке' : '';

  // Оригинал 100% — единственный случай, когда мы называем АКБ оригиналом
  const isOrig100 = /ориг\w*\s*100|100%\s*(orig|or|ориг)|original\s*100%|100%[\s\-]*(or|orig|оригинал)/i.test(s.name);

  if (isOrig100) {
    return {
      label: `Оригинал 100%${frameSuffix}`,
      is_budget: false,
      rank: 0,
      tier: 'orig_100',
      has_frame: hasFrame,
      is_risky: false,
    };
  }

  // ================= АКБ: просто название производителя =================
if (s.category === 'battery') {
  const maker = s.name.match(/VoltPack|Zevo|JCID|Pisen|премиум|усиленная/i);
  let label = 'Стандарт';
  if (maker) {
    const m = maker[0].toLowerCase();
    if (m.includes('voltpack')) label = 'VoltPack';
    else if (m.includes('zevo')) label = 'Zevo';
    else if (m.includes('jcid')) label = 'JCID';
    else if (m.includes('pisen')) label = 'Pisen';
    else if (m.includes('премиум')) label = 'Премиум';
    else if (m.includes('усиленн')) label = 'Усиленная';
  }
  return {
    label,
    is_budget: true,
    rank: label === 'Стандарт' ? 6 : 3,
    tier: label === 'Стандарт' ? 'cheap_copy' : 'good_copy',
    has_frame: false,
    is_risky: false,
  };
}
    return {
      label: `Копия (стандарт)`,
      is_budget: true,
      rank: 6,
      tier: 'cheap_copy',
      has_frame: false,
      is_risky: false,
    };
  }

  // ================= Дисплей =================
  const isOrigSimple =
    (/ориг|original|сервис|донор/i.test(s.name) || /(^|\s)(100%\s*)?OR(\s|,|$)/.test(s.name)) &&
    !/неориг/i.test(s.name);

  if (isOrigSimple) {
    return {
      label: `Оригинал / Сервисный${frameSuffix}`,
      is_budget: false,
      rank: 1,
      tier: 'orig',
      has_frame: hasFrame,
      is_risky: false,
    };
  }

  if (/amoled|oled/i.test(s.name)) {
    return {
      label: `Реплика OLED/AMOLED${frameSuffix}`,
      is_budget: true,
      rank: 2,
      tier: 'oled',
      has_frame: hasFrame,
      is_risky: false,
    };
  }
  if (/in-?cell/i.test(s.name)) {
    return {
      label: `Хорошая копия (INCELL)${frameSuffix}`,
      is_budget: true,
      rank: 3,
      tier: 'incell',
      has_frame: hasFrame,
      is_risky: true,
    };
  }
  if (/\btft\b/i.test(s.name)) {
    return {
      label: `Дешёвая копия (TFT)${frameSuffix}`,
      is_budget: true,
      rank: 4,
      tier: 'tft',
      has_frame: hasFrame,
      is_risky: true,
    };
  }
  if (/\blcd\b/i.test(s.name)) {
    return {
      label: `Дешёвая копия (LCD)${frameSuffix}`,
      is_budget: true,
      rank: 4,
      tier: 'lcd',
      has_frame: hasFrame,
      is_risky: true,
    };
  }

  return {
    label: `Дешёвая копия (стандарт)${frameSuffix}`,
    is_budget: true,
    rank: 5,
    tier: 'cheap_copy',
    has_frame: hasFrame,
    is_risky: true,
  };
}

const groups = new Map();
const accepted = [];

for (const s of source) {
  const models = phoneModels(s).filter(
    (p) => !isAccessory(p.model) && (INCLUDE_TABLETS || !isTablet(p.model)),
  );
  if (!models.length) {
    rejected.push(`нет модели телефона | ${s.name}`);
    continue;
  }

  const v = variant(s);
  accepted.push(`${s.name}  ->  ${models.map((p) => p.model).join(' ; ')}`);

  for (const { brand, model } of models) {
    const key = `${s.category}|${brand}|${model.toLowerCase()}`;
    if (!groups.has(key)) groups.set(key, { category: s.category, brand, model, variants: [] });
    groups.get(key).variants.push({ ...v, price: s.price });
  }
}

const byRank = (a, b) => a.rank - b.rank || a.price - b.price;
const items = [];

for (const g of groups.values()) {
  const hasBetter = g.variants.some((v) => ['orig_100', 'orig', 'oled'].includes(v.tier));

  // "НЕ рекомендуется" только для дисплеев и только если есть что-то лучшее
  if (hasBetter && g.category === 'display') {
    for (const v of g.variants) {
      const frameSuffix = v.has_frame ? ', в рамке' : '';
      if (v.tier === 'incell') {
        v.label = `INCELL (TFT) — НЕ рекомендуется к ремонту${frameSuffix}`;
        v.is_risky = true;
      } else if (v.tier === 'tft' || v.tier === 'lcd' || v.tier === 'cheap_copy') {
        const typeName = v.tier === 'tft' ? 'TFT' : v.tier === 'lcd' ? 'LCD' : 'стандарт';
        v.label = `Дешёвая копия (${typeName}) — НЕ рекомендуется${frameSuffix}`;
        v.is_risky = true;
      }
    }
  }

  const unique = new Map();
  for (const v of g.variants.sort(byRank)) {
    if (!unique.has(v.label)) unique.set(v.label, v);
  }

  const variants = [...unique.values()]
    .sort(byRank)
    .map(({ label, price, is_budget, has_frame, tier, is_risky }) => ({
      label,
      price,
      is_budget,
      has_frame,
      tier,
      is_risky: g.category === 'display' ? is_risky : false,
    }));

  if (!variants.length) continue;

  items.push({
    category: g.category,
    brand: g.brand,
    model: g.model,
    price: variants[0].price,
    variants,
  });
}

if (!items.length) fail('Не найдено ни одной модели');

const brandCounts = {};
items.forEach((i) => {
  const k = `${i.category}/${i.brand}`;
  brandCounts[k] = (brandCounts[k] || 0) + 1;
});
const sample = (a, n) => a.filter((_, i) => i % Math.max(1, Math.floor(a.length / n)) === 0).slice(0, n);

console.log('ПРОЧИТАНО СТРОК:', rows.length);
console.log('В РАЗДЕЛАХ ДИСПЛЕИ/АКБ:', source.length);
console.log('ПРИНЯТО СТРОК:', accepted.length, '| ОТСЕЯНО:', rejected.length);
console.log('МОДЕЛЕЙ:', items.length);
console.log('ПО БРЕНДАМ:', brandCounts);
console.log('ПРИМЕРЫ ПРИНЯТЫХ:\n' + sample(accepted, 25).join('\n'));
console.log('ПРИМЕРЫ ОТСЕЯННЫХ:\n' + sample(rejected, 40).join('\n'));

fs.mkdirSync('assets', { recursive: true });
fs.writeFileSync(
  'assets/prices.json',
  JSON.stringify({ version: process.env.PRICE_VERSION || String(Date.now()), items }, null, 2),
);
console.log('SAVED TO assets/prices.json');
