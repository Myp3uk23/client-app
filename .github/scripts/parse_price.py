const fs = require('fs');
const path = require('path');
const XLSX = require('xlsx');

const BRANDS = [
  ['Huawei Honor', 'Honor'],
  ['Honor', 'Honor'],
  ['Huawei', 'Huawei'],
  ['Apple', 'Apple'],
  ['iPhone', 'Apple'],
  ['Samsung', 'Samsung'],
  ['Galaxy', 'Samsung'],
  ['Xiaomi', 'Xiaomi'],
  ['Redmi', 'Xiaomi'],
  ['POCO', 'Xiaomi'],
  ['Realme', 'Realme'],
  ['OPPO', 'OPPO'],
  ['Vivo', 'Vivo'],
  ['OnePlus', 'OnePlus'],
  ['Google Pixel', 'Google'],
  ['Pixel', 'Google'],
  ['Tecno', 'Tecno'],
  ['Infinix', 'Infinix'],
  ['Nokia', 'Nokia'],
  ['Motorola', 'Motorola'],
  ['Sony', 'Sony'],
  ['Meizu', 'Meizu'],
  ['ZTE', 'ZTE'],
  ['Nothing', 'Nothing'],
];

function toFloat(v) {
  if (v === null || v === undefined) return null;
  if (typeof v === 'number') return isFinite(v) ? v : null;
  let s = String(v).replace(/\u00a0/g, '').replace(/\s+/g, '').replace(',', '.');
  s = s.replace(/[^0-9.\-]/g, '');
  const n = parseFloat(s);
  return isNaN(n) ? null : n;
}

function cleanModel(s) {
  let r = s.replace(/\([^)]*\)/g, ' ');
  r = r.split('+')[0].split(',')[0];
  r = r.replace(/\b(amoled|oled|lcd|tft|inc|incell|ориг\w*|копия|сервис\w*|черн\w*|бел\w*|син\w*|золот\w*|серебр\w*|без\s+рамки|в\s+сборе|шт)\b/gi, ' ');
  r = r.replace(/\s+/g, ' ').trim();
  return r;
}

function extractBrandModel(name) {
  let text = name.trim().replace(/^(дисплейный\s+модуль|дисплей|экран|акб|аккумуляторная\s+батарея|аккумулятор|батарея)\b[\s,:\-]*(для\s+)?/i, '').trim();
  for (const [alias, brand] of BRANDS) {
    const re = new RegExp('(?<![a-zа-я0-9])' + alias.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '(?![a-zа-я0-9])', 'i');
    const m = re.exec(text);
    if (m) {
      let model;
      const lowAlias = alias.toLowerCase();
      if (lowAlias === 'iphone' || lowAlias === 'galaxy' || lowAlias === 'pixel') {
        model = text.slice(m.index);
      } else {
        model = text.slice(m.index + m[0].length);
      }
      model = cleanModel(model);
      return [brand, model || 'Без модели'];
    }
  }
  const fallback = cleanModel(text).slice(0, 60) || name.slice(0, 60);
  return ['Другие', fallback];
}

function detectCategory(name) {
  const low = name.toLowerCase();
  const bad = [
    'плат', 'контроллер', 'bms', 'программатор', 'jcid', 'шлейф',
    'разъем', 'разъём', 'клемм', 'паяльн', 'стекл', 'пленк', 'плёнк',
    'кнопк', 'скотч', 'инструмент', 'станция', 'анализатор', 'ламп', 'корпус', 'крышк'
  ];
  for (const w of bad) {
    if (low.includes(w)) return null;
  }
  if (low.includes('акб') || low.includes('аккумулятор') || low.includes('батаре')) return 'battery';
  if (low.includes('дисплей') || low.includes('экран') || (low.includes('модуль') && (low.includes('amoled') || low.includes('oled') || low.includes('lcd')))) return 'display';
  return null;
}

function groupCategoryFromTitle(text) {
  const low = text.toLowerCase();
  if (low.includes('диспле')) return 'display';
  if (low.includes('аккумулятор') || low.includes('батаре')) return 'battery';
  return null;
}

function findPriceFile() {
  const files = fs.readdirSync('.');
  for (const f of files) {
    const low = f.toLowerCase();
    if (low.endsWith('.xls') || low.endsWith('.xlsx')) {
      if (!f.startsWith('~$') && !f.startsWith('.')) return f;
    }
  }
  if (fs.existsSync('price')) {
    const pf = fs.readdirSync('price');
    for (const f of pf) {
      const low = f.toLowerCase();
      if (low.endsWith('.xls') || low.endsWith('.xlsx')) {
        if (!f.startsWith('~$') && !f.startsWith('.')) return path.join('price', f);
      }
    }
  }
  return null;
}

function processRows(allRows) {
  console.log('Всего строк прочитано:', allRows.length);

  let nameCol = -1;
  let priceCol = -1;
  let fallbackPriceCol = -1;
  let maxHeaderRow = -1;

  const scanRows = Math.min(allRows.length, 25);
  for (let r = 0; r < scanRows; r++) {
    const row = allRows[r] || [];
    for (let c = 0; c < Math.min(row.length, 40); c++) {
      const raw = String(row[c] || '').toLowerCase().replace(/\s+/g, ' ').trim();
      if (!raw) continue;

      if (raw.includes('номенклатура') || raw.includes('наименование')) {
        nameCol = c;
        maxHeaderRow = Math.max(maxHeaderRow, r);
      }
      if (raw.includes('оптов')) {
        priceCol = c;
        maxHeaderRow = Math.max(maxHeaderRow, r);
      }
      if (raw.includes('рознич') && fallbackPriceCol < 0) {
        fallbackPriceCol = c;
        maxHeaderRow = Math.max(maxHeaderRow, r);
      }
      if (raw === 'цена' || raw.startsWith('цена')) {
        maxHeaderRow = Math.max(maxHeaderRow, r);
      }
    }
  }

  if (priceCol < 0) priceCol = fallbackPriceCol;
  if (nameCol < 0 && priceCol >= 0) nameCol = Math.max(0, priceCol - 9);

  console.log('Шапка: nameCol=' + nameCol + ', priceCol=' + priceCol + ', startRow=' + (maxHeaderRow + 1));

  if (priceCol < 0 || maxHeaderRow < 0) return [];

  const startRow = maxHeaderRow + 1;
  const best = new Map();
  const accepted = [];
  const rejected = [];
  let currentGroup = null;

  for (let r = startRow; r < allRows.length; r++) {
    const row = allRows[r] || [];
    let nameVal = nameCol >= 0 && nameCol < row.length ? row[nameCol] : null;

    if (!nameVal || typeof nameVal !== 'string' || nameVal.trim().length < 3 || /^\d\d-\d+/.test(nameVal.trim())) {
      const startC = nameCol >= 0 ? nameCol : Math.max(0, priceCol - 6);
      for (let c = startC; c < priceCol && c < row.length; c++) {
        const v = row[c];
        if (typeof v === 'string' && v.trim().length > 5 && !/^\d\d-\d+/.test(v.trim())) {
          nameVal = v;
          break;
        }
      }
    }

    if (!nameVal || typeof nameVal !== 'string' || nameVal.trim().length < 3) continue;

    const price = toFloat(priceCol < row.length ? row[priceCol] : null);
    const name = nameVal.trim().replace(/^\d\d-\d+\s*/, '');

    // Строка без цены — возможно, это заголовок группы (ДИСПЛЕИ, АККУМУЛЯТОРНЫЕ БАТАРЕИ и т.п.)
    if (price === null || price <= 0) {
      const grp = groupCategoryFromTitle(name);
      if (grp) {
        currentGroup = grp;
      } else if (name.length < 60 && name === name.toUpperCase()) {
        // другой крупный заголовок (АКСЕССУАРЫ, ОБОРУДОВАНИЕ) — сбрасываем группу
        currentGroup = null;
      }
      continue;
    }

    let cat = detectCategory(name);
    if (!cat && currentGroup) cat = currentGroup;

    if (!cat) {
      if (rejected.length < 8 && (name.toLowerCase().includes('диспл') || name.toLowerCase().includes('акб') || name.toLowerCase().includes('аккум'))) {
        rejected.push(name.slice(0, 120));
      }
      continue;
    }

    const [brand, model] = extractBrandModel(name);
    if (!model) continue;

    const key = cat + '|' + brand.toLowerCase() + '|' + model.toLowerCase();
    if (accepted.length < 12) accepted.push(cat + ' | ' + brand + ' | ' + model + ' | ' + price);

    if (!best.has(key) || price < best.get(key).price) {
      best.set(key, { category: cat, brand: brand, model: model, price: Math.round(price * 100) / 100 });
    }
  }

  console.log('Примеры отсеянных:', rejected);
  console.log('Примеры принятых:', accepted);
  return Array.from(best.values());
}

function demoItems() {
  return [
    { category: 'display', brand: 'Apple', model: 'iPhone 11', price: 4500 },
    { category: 'display', brand: 'Apple', model: 'iPhone 12', price: 7500 },
    { category: 'display', brand: 'Apple', model: 'iPhone 13', price: 9500 },
    { category: 'battery', brand: 'Apple', model: 'iPhone 11', price: 1200 },
    { category: 'battery', brand: 'Samsung', model: 'Galaxy A52', price: 1500 },
  ];
}

function writeJson(items, version) {
  fs.mkdirSync('assets', { recursive: true });
  const data = { version: version, items: items };
  fs.writeFileSync('assets/prices.json', JSON.stringify(data, null, 2), 'utf8');
  console.log('Записано позиций:', items.length);
}

function main() {
  const version = process.env.PRICE_VERSION || String(Date.now());
  const file = findPriceFile();

  if (!file) {
    console.log('Excel-файл не найден, использую демо-прайс');
    writeJson(demoItems(), version);
    return;
  }

  console.log('Парсим файл:', file);
  const wb = XLSX.readFile(file);
  const sheetName = wb.SheetNames.includes('ЛИСТ_1') ? 'ЛИСТ_1' : wb.SheetNames[0];
  const sheet = wb.Sheets[sheetName];
  const allRows = XLSX.utils.sheet_to_json(sheet, { header: 1, raw: true, defval: null });

  const items = processRows(allRows);
  console.log('Найдено позиций после фильтра:', items.length);

  if (items.length === 0) {
    console.log('Подходящих позиций не найдено, оставляю демо-прайс');
    writeJson(demoItems(), version);
    return;
  }

  items.sort((a, b) => (a.category + a.brand + a.model).localeCompare(b.category + b.brand + b.model));
  writeJson(items, version);
}

main();
