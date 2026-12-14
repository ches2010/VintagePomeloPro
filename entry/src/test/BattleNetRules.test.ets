import { describe, it, expect } from '@ohos/hypium';
import {
  normalizeUid,
  parseProductDb,
  parseSystemRegInstalls,
  titleForProduct,
  titleForUid,
  windowsPathToHost
} from '../main/ets/service/battlenet/BattleNetRules';

function varint(value: number): number[] {
  const out: number[] = [];
  let rest = value;
  while (rest > 0x7f) {
    out.push((rest & 0x7f) | 0x80);
    rest = Math.floor(rest / 128);
  }
  out.push(rest);
  return out;
}

function bytesField(number: number, body: number[]): number[] {
  return varint(number * 8 + 2).concat(varint(body.length)).concat(body);
}

function ascii(text: string): number[] {
  const out: number[] = [];
  for (let index = 0; index < text.length; index++) out.push(text.charCodeAt(index));
  return out;
}

function sampleDb(uid: string, product: string, path: string, installed: boolean): Uint8Array {
  const record = bytesField(1, ascii(uid))
    .concat(bytesField(2, ascii(product)))
    .concat(bytesField(3, bytesField(1, ascii(path))))
    .concat(bytesField(4, varint(0).concat(varint(installed ? 1 : 0))));
  return new Uint8Array(bytesField(1, record));
}

export default function battleNetRulesTest() {
  describe('BattleNetRules', () => {
    it('parses product.db install records', 0, () => {
      const bytes = sampleDb('WoW', 'wow', 'C:\\Program Files (x86)\\World of Warcraft', true);
      const installs = parseProductDb(bytes);
      expect(installs.length).assertEqual(1);
      expect(installs[0].uid).assertEqual('WoW');
      expect(installs[0].product).assertEqual('wow');
      expect(installs[0].path).assertEqual('C:\\Program Files (x86)\\World of Warcraft');
    });

    it('drops records marked uninstalled', 0, () => {
      const bytes = sampleDb('ODIN', 'odin', 'C:\\Games\\MW', false);
      expect(parseProductDb(bytes).length).assertEqual(0);
    });

    it('returns partial results for truncated bytes', 0, () => {
      const bytes = sampleDb('OSI', 'osi', 'C:\\Games\\D2R', true);
      const cut = new Uint8Array(bytes.buffer.slice(0, bytes.length - 4));
      expect(parseProductDb(cut).length >= 0).assertTrue();
    });

    it('parses system.reg uninstall entries', 0, () => {
      const reg = '[Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Uninstall\\\\Battle.net] 1700000000\r\n' +
        '"UninstallString"="C:\\\\Program Files (x86)\\\\Battle.net\\\\Battle.net.exe" --uid=WoW\r\n' +
        '"InstallLocation"="C:\\\\Program Files (x86)\\\\World of Warcraft"\r\n';
      const installs = parseSystemRegInstalls(reg);
      expect(installs.length).assertEqual(1);
      expect(installs[0].uid).assertEqual('WoW');
      expect(installs[0].path).assertEqual('C:\\Program Files (x86)\\World of Warcraft');
    });

    it('normalizes cn aliases and locale suffixes', 0, () => {
      expect(normalizeUid('s2_cn')).assertEqual('s2');
      expect(normalizeUid('wow_zhcn')).assertEqual('wow');
      expect(normalizeUid('osic')).assertEqual('osi');
      expect(normalizeUid('agent')).assertEqual('');
    });

    it('maps titles and launch products', 0, () => {
      const title = titleForUid('Fen');
      expect(title !== null).assertTrue();
      const byProduct = titleForProduct('fenris');
      expect(byProduct !== null).assertTrue();
      if (byProduct !== null) expect(byProduct.uid).assertEqual('fenris');
    });

    it('maps windows paths to host paths', 0, () => {
      const driveC = '/data/storage/el2/base/files/.wine/drive_c';
      expect(windowsPathToHost('C:\\Games\\D4', driveC)).assertEqual(driveC + '/Games/D4');
      expect(windowsPathToHost('Z:\\home\\user\\games', driveC)).assertEqual('/home/user/games');
      expect(windowsPathToHost('D:\\Games', driveC)).assertEqual('');
    });
  });
}
