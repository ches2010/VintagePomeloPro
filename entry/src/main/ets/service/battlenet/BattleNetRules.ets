/**
 * 战网库识别规则（纯函数 + 静态数据，便于单测）。
 *
 * 移植自 DroidDeck 的 BattleNet.kt / droiddeck-battlenet：
 *  - Agent 维护的 product.db（protobuf）是安装记录的主来源；
 *  - Wine 的 system.reg 中 Battle.net 安装器写入的 Uninstall 项是回退来源；
 *  - uid → 标题/产品码是静态表，未收录的 uid 一律不猜（避免把运行库当成游戏）。
 *
 * 本文件不碰文件系统与 UI，路径换算也放在这里，方便 host 侧测试。
 */

import util from '@ohos.util';

export interface BattleNetTitle {
  uid: string;
  title: string;
  /** 传给 Battle.net Launcher 的 --exec=launch 产品码。 */
  product: string;
  /** WoW 系列的安装目录后缀，用于区分同 code 的多个产品。 */
  flavor: string;
  /** 去重用的稳定代号（同 code 视为同一张卡片）。 */
  code: string;
}

export interface BattleNetInstall {
  uid: string;
  product: string;
  /** Windows 形式路径，如 C:\Program Files (x86)\World of Warcraft。 */
  path: string;
  installed: boolean;
}

/**
 * Battle.net 产品表。uid 小写，product 小写，code 保持客户端里的写法。
 * 该表只影响“能不能显示成一张卡片”，不影响能否启动：
 * 未收录的 uid 会跳过，避免误把 Agent/运行库渲染成游戏。
 */
const TITLES: BattleNetTitle[] = [
  { uid: 'wow', title: 'World of Warcraft', product: 'wow', flavor: '_retail_', code: 'WoW' },
  { uid: 'wow_classic', title: 'World of Warcraft Classic', product: 'wow_classic', flavor: '_classic_', code: 'WoWC' },
  { uid: 'wow_classic_era', title: 'World of Warcraft Classic Era', product: 'wow_classic_era', flavor: '_classic_era_', code: 'WoWCE' },
  { uid: 'wow_classic_anniversary', title: 'World of Warcraft Classic Anniversary', product: 'wow_anniversary', flavor: '_anniversary_', code: 'WoWCA' },
  { uid: 'diablo3', title: 'Diablo III', product: 'd3', flavor: '', code: 'D3' },
  { uid: 'd3cn', title: 'Diablo III', product: 'd3', flavor: '', code: 'D3CN' },
  { uid: 's2', title: 'StarCraft II', product: 's2', flavor: '', code: 'S2' },
  { uid: 's1', title: 'StarCraft: Remastered', product: 's1', flavor: '', code: 'S1' },
  { uid: 'hs_beta', title: 'Hearthstone', product: 'hsb', flavor: '', code: 'WTCG' },
  { uid: 'heroes', title: 'Heroes of the Storm', product: 'hero', flavor: '', code: 'Hero' },
  { uid: 'prometheus', title: 'Overwatch 2', product: 'pro', flavor: '', code: 'Pro' },
  { uid: 'w3', title: 'Warcraft III: Reforged', product: 'w3', flavor: '', code: 'W3' },
  { uid: 'viper', title: 'Call of Duty: Black Ops 4', product: 'viper', flavor: '', code: 'VIPR' },
  { uid: 'odin', title: 'Call of Duty: Modern Warfare', product: 'odin', flavor: '', code: 'ODIN' },
  { uid: 'lazarus', title: 'Call of Duty: MW2 Campaign Remastered', product: 'lazr', flavor: '', code: 'LAZR' },
  { uid: 'zeus', title: 'Call of Duty: Black Ops Cold War', product: 'zeus', flavor: '', code: 'ZEUS' },
  { uid: 'fore', title: 'Call of Duty: Vanguard', product: 'fore', flavor: '', code: 'FORE' },
  { uid: 'auks', title: 'Call of Duty: Modern Warfare II', product: 'auks', flavor: '', code: 'AUKS' },
  { uid: 'pinta', title: 'Call of Duty: Modern Warfare III', product: 'pinta', flavor: '', code: 'PNTA' },
  { uid: 'osi', title: 'Diablo II: Resurrected', product: 'osi', flavor: '', code: 'OSI' },
  { uid: 'fenris', title: 'Diablo IV', product: 'fenris', flavor: '', code: 'Fen' },
  { uid: 'fen', title: 'Diablo IV', product: 'fenris', flavor: '', code: 'Fen' },
  { uid: 'd1', title: 'Diablo', product: 'drtl', flavor: '', code: 'D1' },
  { uid: 'w1', title: 'Warcraft: Orcs & Humans', product: 'war1', flavor: '', code: 'W1' },
  { uid: 'w2', title: 'Warcraft II: Battle.net Edition', product: 'w2bn', flavor: '', code: 'W2' },
  { uid: 'w1r', title: 'Warcraft: Remastered', product: 'w1r', flavor: '', code: 'W1R' },
  { uid: 'w2r', title: 'Warcraft II: Remastered', product: 'w2r', flavor: '', code: 'W2R' },
  { uid: 'gryphon', title: 'Warcraft Rumble', product: 'gryphon', flavor: '', code: 'GRY' },
  { uid: 'aris', title: 'Doom: The Dark Ages', product: 'aris', flavor: '', code: 'ARIS' },
  { uid: 'scorpio', title: 'Sea of Thieves', product: 'scor', flavor: '', code: 'SCOR' },
  { uid: 'arkansas', title: 'The Outer Worlds 2', product: 'ark', flavor: '', code: 'ARK' },
  { uid: 'aqua', title: 'Avowed', product: 'aqua', flavor: '', code: 'AQUA' },
  { uid: 'libra', title: "Tony Hawk's Pro Skater 3 + 4", product: 'lbra', flavor: '', code: 'LBRA' },
  { uid: 'wlby', title: "Crash Bandicoot 4: It's About Time", product: 'wlby', flavor: '', code: 'WLBY' },
  { uid: 'rtro', title: 'Blizzard Arcade Collection', product: 'rtro', flavor: '', code: 'RTRO' },
  { uid: 'anbs', title: 'Diablo Immortal', product: 'anbs', flavor: '', code: 'ANBS' }
];

/** 国服客户端沿用同一产品但换 uid，保持商店身份一致。 */
const CN_UIDS: string[][] = [
  ['s2_cn', 's2'],
  ['osic', 'osi'],
  ['anbs_cn', 'anbs']
];

const LOCALES: string[] = [
  'enus', 'engb', 'dede', 'eses', 'esmx', 'frfr', 'itit', 'kokr', 'plpl',
  'ptbr', 'ptpt', 'ruru', 'zhcn', 'zhtw', 'jajp', 'thth', 'trtr', 'arsa'
];

function isLocaleSuffix(value: string): boolean {
  for (let index = 0; index < LOCALES.length; index++) {
    if (LOCALES[index] === value) return true;
  }
  return false;
}

/** 把客户端里的 uid 规范成表内 uid；不认识返回空串。 */
export function normalizeUid(uid: string): string {
  const id = uid.trim().toLowerCase();
  if (id.length === 0) return '';
  for (let index = 0; index < TITLES.length; index++) {
    if (TITLES[index].uid === id) return id;
  }
  for (let index = 0; index < CN_UIDS.length; index++) {
    if (CN_UIDS[index][0] === id) return CN_UIDS[index][1];
  }
  const underscore = id.lastIndexOf('_');
  if (underscore <= 0) return '';
  const base = id.substring(0, underscore);
  if (!isLocaleSuffix(id.substring(underscore + 1))) return '';
  for (let index = 0; index < TITLES.length; index++) {
    if (TITLES[index].uid === base) return base;
  }
  for (let index = 0; index < CN_UIDS.length; index++) {
    if (CN_UIDS[index][0] === base) return CN_UIDS[index][1];
  }
  return '';
}

export function titleForUid(uid: string): BattleNetTitle | null {
  const id = normalizeUid(uid);
  if (id.length === 0) return null;
  for (let index = 0; index < TITLES.length; index++) {
    if (TITLES[index].uid === id) return TITLES[index];
  }
  return null;
}

export function titleForProduct(product: string): BattleNetTitle | null {
  const code = product.trim().toLowerCase();
  if (code.length === 0) return null;
  for (let index = 0; index < TITLES.length; index++) {
    if (TITLES[index].product === code) return TITLES[index];
  }
  for (let index = 0; index < TITLES.length; index++) {
    if (TITLES[index].code.toLowerCase() === code) return TITLES[index];
  }
  return null;
}

/** 启动参数与 droiddeck-battlenet 一致：单个 argv，`--exec=launch <product>`。 */
export function launchArgumentsFor(title: BattleNetTitle): string[] {
  const product = title.product.length > 0 ? title.product : title.uid;
  return ['--exec=launch ' + product];
}

/** Windows 路径 → 鸿蒙侧 host 路径。只处理 C: 与 Z:，其余盘符不猜。 */
export function windowsPathToHost(windowsPath: string, driveC: string): string {
  const text = windowsPath.trim().replace(/\//g, '\\');
  if (text.length < 3 || text.charAt(1) !== ':') return '';
  const letter = text.charAt(0).toLowerCase();
  let rest = text.substring(2);
  while (rest.startsWith('\\')) rest = rest.substring(1);
  if (rest.length === 0) return '';
  if (letter === 'c') return driveC + '/' + rest.replace(/\\/g, '/');
  if (letter === 'z') return '/' + rest.replace(/\\/g, '/');
  return '';
}

class PbVarint {
  value: number = 0;
  next: number = 0;
  ok: boolean = false;
}

function readVarint(bytes: Uint8Array, at: number, limit: number): PbVarint {
  const out = new PbVarint();
  let value = 0;
  let shift = 0;
  let index = at;
  while (index < limit && shift < 63) {
    const byte = bytes[index];
    index += 1;
    value += (byte & 0x7f) * Math.pow(2, shift);
    if ((byte & 0x80) === 0) {
      out.value = value;
      out.next = index;
      out.ok = true;
      return out;
    }
    shift += 7;
  }
  return out;
}

class PbFieldHead {
  number: number = 0;
  wire: number = 0;
  bodyStart: number = 0;
  bodyEnd: number = 0;
  next: number = 0;
  ok: boolean = false;
}

function readFieldHead(bytes: Uint8Array, at: number, limit: number): PbFieldHead {
  const head = new PbFieldHead();
  const tag = readVarint(bytes, at, limit);
  if (!tag.ok) return head;
  head.number = Math.floor(tag.value / 8);
  head.wire = tag.value % 8;
  head.bodyStart = tag.next;
  head.bodyEnd = tag.next;
  head.next = tag.next;
  if (head.wire === 0) {
    const value = readVarint(bytes, tag.next, limit);
    if (!value.ok) return head;
    head.next = value.next;
    head.ok = true;
    return head;
  }
  if (head.wire === 1) {
    if (tag.next + 8 > limit) return head;
    head.next = tag.next + 8;
    head.ok = true;
    return head;
  }
  if (head.wire === 5) {
    if (tag.next + 4 > limit) return head;
    head.next = tag.next + 4;
    head.ok = true;
    return head;
  }
  if (head.wire === 2) {
    const size = readVarint(bytes, tag.next, limit);
    if (!size.ok) return head;
    head.bodyStart = size.next;
    head.bodyEnd = size.next + size.value;
    if (head.bodyEnd > limit) return head;
    head.next = head.bodyEnd;
    head.ok = true;
    return head;
  }
  return head;
}

function decodeUtf8(bytes: Uint8Array, start: number, end: number): string {
  if (end <= start) return '';
  try {
    const decoder = util.TextDecoder.create('utf-8', { fatal: false });
    return decoder.decodeWithStream(bytes.subarray(start, end), { stream: false });
  } catch (error) {
    return '';
  }
}

/** 取子 message 里第一个指定编号的字符串字段（product.db 的 (3,1) 安装目录）。 */
function firstStringField(bytes: Uint8Array, start: number, end: number, number: number): string {
  let at = start;
  while (at < end) {
    const head = readFieldHead(bytes, at, end);
    if (!head.ok || head.next <= at) return '';
    if (head.number === number && head.wire === 2) return decodeUtf8(bytes, head.bodyStart, head.bodyEnd);
    at = head.next;
  }
  return '';
}

/** 取子 message 里第二个 varint 字段（product.db 的 (4,1)[1] 已安装标记）。 */
function secondVarintField(bytes: Uint8Array, start: number, end: number): number {
  let at = start;
  let seen = 0;
  while (at < end) {
    const head = readFieldHead(bytes, at, end);
    if (!head.ok || head.next <= at) return 0;
    if (head.wire === 0) {
      seen += 1;
      if (seen === 2) {
        const value = readVarint(bytes, at, end);
        return value.ok ? value.value : 0;
      }
    }
    at = head.next;
  }
  return 0;
}

function parseInstallRecord(bytes: Uint8Array, start: number, end: number): BattleNetInstall | null {
  let uid = '';
  let product = '';
  let path = '';
  let installed = true;
  let sawInstalled = false;
  let at = start;
  while (at < end) {
    const head = readFieldHead(bytes, at, end);
    if (!head.ok || head.next <= at) break;
    if (head.number === 1 && head.wire === 2) {
      uid = decodeUtf8(bytes, head.bodyStart, head.bodyEnd);
    } else if (head.number === 2 && head.wire === 2) {
      product = decodeUtf8(bytes, head.bodyStart, head.bodyEnd);
    } else if (head.number === 3 && head.wire === 2) {
      path = firstStringField(bytes, head.bodyStart, head.bodyEnd, 1);
    } else if (head.number === 4 && head.wire === 2) {
      sawInstalled = true;
      installed = secondVarintField(bytes, head.bodyStart, head.bodyEnd) !== 0;
    }
    at = head.next;
  }
  if (uid.length === 0 || path.length === 0) return null;
  if (sawInstalled && !installed) return null;
  const record: BattleNetInstall = { uid: uid, product: product, path: path, installed: installed };
  return record;
}

/**
 * 解析 Agent 的 product.db。
 * 顶层 repeated field 1 = 安装记录；记录内 1=uid、2=product、3{1}=安装目录、4{...}=状态。
 * 任何结构错误都返回已解析出的部分（不抛异常），避免一个坏文件让整个库扫描失败。
 */
export function parseProductDb(bytes: Uint8Array): BattleNetInstall[] {
  const out: BattleNetInstall[] = [];
  let at = 0;
  while (at < bytes.length) {
    const head = readFieldHead(bytes, at, bytes.length);
    if (!head.ok || head.next <= at) break;
    if (head.number === 1 && head.wire === 2) {
      const record = parseInstallRecord(bytes, head.bodyStart, head.bodyEnd);
      if (record !== null) out.push(record);
    }
    at = head.next;
  }
  return out;
}

function unescapeReg(value: string): string {
  let out = '';
  let index = 0;
  while (index < value.length) {
    const char = value.charAt(index);
    index += 1;
    if (char !== '\\' || index >= value.length) {
      out += char;
      continue;
    }
    const escaped = value.charAt(index);
    index += 1;
    if (escaped === 'n') {
      out += '\n';
    } else if (escaped === 'r') {
      out += '\r';
    } else if (escaped === 't') {
      out += '\t';
    } else {
      out += escaped;
    }
  }
  return out;
}

const SECTION = /^\[(.+)\](?:\s+\d+)?\s*$/;
const VALUE = /^"((?:[^"\\]|\\.)*)"=(?:str\(\d+\):)?\"((?:[^\"\\\\]|\\\\.)*)\"\s*$/;
const UID_ARG = /--uid=([A-Za-z0-9_.-]+)/;

/**
 * 从 Wine 的 system.reg 里读 Battle.net 安装器留下的 Uninstall 项。
 * 只在 product.db 缺失/为空时使用（老 prefix、被清理过的 Agent 目录）。
 */
export function parseSystemRegInstalls(text: string): BattleNetInstall[] {
  const out: BattleNetInstall[] = [];
  const lines = text.split('\n');
  let inside = false;
  let uid = '';
  let location = '';
  const flush = (): void => {
    if (uid.length === 0 || location.length === 0) {
      uid = '';
      location = '';
      return;
    }
    const record: BattleNetInstall = { uid: uid, product: '', path: location, installed: true };
    out.push(record);
    uid = '';
    location = '';
  };
  for (let index = 0; index < lines.length; index++) {
    const line = lines[index].replace(/\r$/, '');
    if (line.startsWith('[')) {
      flush();
      const section = SECTION.exec(line);
      inside = section !== null && section[1].toLowerCase().indexOf('currentversion\\uninstall\\') >= 0;
      continue;
    }
    if (!inside) continue;
    const pair = VALUE.exec(line);
    if (pair === null) continue;
    const name = unescapeReg(pair[1]).toLowerCase();
    const value = unescapeReg(pair[2]);
    if (name === 'uninstallstring') {
      if (value.toLowerCase().indexOf('battle.net') >= 0) {
        const match = UID_ARG.exec(value);
        uid = match !== null ? match[1] : '';
      }
    } else if (name === 'installlocation') {
      location = value;
    }
  }
  flush();
  return out;
}
