/**
 * 战网（Battle.net）库接入。
 *
 * 设计要点（与旧柚 Pro 既有结构对齐）：
 *  - 不新增 LaunchKind：战网客户端与其游戏都是 Wine 程序，复用 WINE_EXE 通道，
 *    因此 AppSessionService / LauncherAdapterRegistry 零改动；
 *  - 卡片是“扫出来”的，不落缓存真相：每次 scan 都重新读 prefix 里的安装记录；
 *  - 已安装判定先看 product.db（Agent），为空再退回 system.reg（安装器）；
 *  - 游戏启动沿用 `Battle.net Launcher.exe --exec=launch <product>`，
 *    由客户端负责鉴权/更新，和 Steam 卡片走 `steam.exe -applaunch` 是同一思路。
 */

import { fileIo as fs } from '@kit.CoreFileKit';
import { AppDescriptor, AppSource, LaunchKind } from '../../model/AppModels';
import { AppSettingsStore } from '../AppSettingsStore';
import { hilog } from '../LogService';
import { wineDriveCForContainer } from '../GameContainer';
import {
  BattleNetInstall,
  BattleNetTitle,
  launchArgumentsFor,
  parseProductDb,
  parseSystemRegInstalls,
  titleForUid,
  windowsPathToHost
} from './BattleNetRules';

const DOMAIN: number = 0x0B1E;
const TAG: string = 'BattleNet';
const CLIENT_DIR_NAME: string = 'Program Files (x86)/Battle.net';
const LAUNCHER_NAME: string = 'Battle.net Launcher.exe';
const PRODUCT_DB: string = 'ProgramData/Battle.net/Agent/product.db';
const CARD_PREFIX: string = 'battlenet-';
const CLIENT_CARD_ID: string = 'battlenet-client';

function readAllBytes(path: string): Uint8Array | null {
  try {
    const stat = fs.statSync(path);
    if (stat.size <= 0) return null;
    const buffer = new ArrayBuffer(stat.size);
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    try {
      fs.readSync(file.fd, buffer);
    } finally {
      fs.closeSync(file);
    }
    return new Uint8Array(buffer);
  } catch (error) {
    return null;
  }
}

function readAllText(path: string): string {
  try {
    return fs.readTextSync(path);
  } catch (error) {
    return '';
  }
}

function exists(path: string): boolean {
  try {
    return fs.accessSync(path);
  } catch (error) {
    return false;
  }
}

export class BattleNetLocalService {
  private static instance: BattleNetLocalService | null = null;
  private cards: AppDescriptor[] = [];

  static getInstance(): BattleNetLocalService {
    if (!BattleNetLocalService.instance) BattleNetLocalService.instance = new BattleNetLocalService();
    return BattleNetLocalService.instance;
  }

  private driveC(): string {
    return wineDriveCForContainer('default');
  }

  getClientDirectory(): string {
    return this.driveC() + '/' + CLIENT_DIR_NAME;
  }

  getLauncherPath(): string {
    return this.getClientDirectory() + '/' + LAUNCHER_NAME;
  }

  isInstalled(): boolean {
    return exists(this.getLauncherPath());
  }

  private productDbPath(): string {
    return this.driveC() + '/' + PRODUCT_DB;
  }

  /** system.reg 在 prefix 根（drive_c 的上一级）。 */
  private systemRegPath(): string {
    const drive = this.driveC();
    const slash = drive.lastIndexOf('/');
    if (slash <= 0) return '';
    return drive.substring(0, slash) + '/system.reg';
  }

  private installs(): BattleNetInstall[] {
    const bytes = readAllBytes(this.productDbPath());
    if (bytes !== null) {
      const records = parseProductDb(bytes);
      if (records.length > 0) return records;
    }
    const reg = this.systemRegPath();
    if (reg.length === 0) return [];
    return parseSystemRegInstalls(readAllText(reg));
  }

  getCards(): AppDescriptor[] {
    return this.cards.slice();
  }

  clientCard(): AppDescriptor {
    const directory = this.getClientDirectory();
    const card: AppDescriptor = {
      id: CLIENT_CARD_ID,
      title: 'Battle.net',
      source: AppSource.DOWNLOAD,
      directory: directory,
      coverPath: '',
      available: this.isInstalled(),
      launchTarget: {
        kind: LaunchKind.WINE_EXE,
        executable: this.getLauncherPath(),
        arguments: [],
        workingDirectory: directory
      },
      displayModeOverride: null
    };
    return card;
  }

  scan(): AppDescriptor[] {
    if (!this.isInstalled()) {
      this.cards = [];
      return [];
    }
    hilog.info(DOMAIN, TAG, 'scan client=%{public}s db=%{public}s', this.getLauncherPath(), this.productDbPath());
    const result: AppDescriptor[] = [this.clientCard()];
    const installs = this.installs();
    const seen: Set<string> = new Set<string>();
    for (let index = 0; index < installs.length; index++) {
      const install = installs[index];
      const title = titleForUid(install.uid);
      if (title === null) {
        hilog.info(DOMAIN, TAG, 'skip unknown uid=%{public}s', install.uid);
        continue;
      }
      // 同一 code 的多个产品（WoW 正式服/怀旧服）只留一张卡片，避免库页重复。
      if (seen.has(title.code)) continue;
      const card = this.gameCard(install, title);
      if (card === null) continue;
      seen.add(title.code);
      result.push(card);
    }
    this.cards = result;
    hilog.info(DOMAIN, TAG, 'scan: installed=%{public}d cards=%{public}d', installs.length, result.length);
    return result;
  }

  private gameCard(install: BattleNetInstall, title: BattleNetTitle): AppDescriptor | null {
    const directory = windowsPathToHost(install.path, this.driveC());
    if (directory.length === 0 || !exists(directory)) {
      hilog.info(DOMAIN, TAG, 'skip missing folder uid=%{public}s path=%{public}s', install.uid, install.path);
      return null;
    }
    const id = CARD_PREFIX + title.code.toLowerCase();
    const settings = AppSettingsStore.getInstance().getAppSettings(id);
    const card: AppDescriptor = {
      id: id,
      title: settings.customTitle.length > 0 ? settings.customTitle : title.title,
      source: AppSource.DOWNLOAD,
      directory: directory,
      coverPath: settings.customCover,
      available: true,
      launchTarget: {
        kind: LaunchKind.WINE_EXE,
        executable: this.getLauncherPath(),
        arguments: launchArgumentsFor(title),
        workingDirectory: this.getClientDirectory()
      },
      displayModeOverride: settings.displayModeOverride
    };
    return card;
  }
}
