import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { HomeworkTemplate, TemplateCatalog } from '../model/Homework';

const URL = 'https://raw.githubusercontent.com/Liu223344/huawei_homework/main/templates/catalog.json';
const CACHE = 'catalog_json';

export interface CatalogResult {
  catalog: TemplateCatalog;
  source: string;
  message: string;
}

export class TemplateService {
  private context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  private parse(raw: string): TemplateCatalog {
    const catalog = JSON.parse(raw) as TemplateCatalog;
    if (!catalog || !Number.isInteger(catalog.version) || catalog.version < 1 ||
      !Array.isArray(catalog.templates) || catalog.templates.length === 0 || catalog.templates.length > 30) {
      throw new Error('模板库结构无效');
    }
    const ids = new Set<string>();
    for (const template of catalog.templates) {
      this.validateTemplate(template);
      if (ids.has(template.id)) {
        throw new Error('模板 ID 重复');
      }
      ids.add(template.id);
    }
    return catalog;
  }

  private validateTemplate(template: HomeworkTemplate): void {
    if (!template || typeof template.id !== 'string' || !template.id.trim() ||
      typeof template.title !== 'string' || !template.title.trim() || template.title.length > 60 ||
      typeof template.description !== 'string' || template.description.length > 160 ||
      !Array.isArray(template.steps) || template.steps.length === 0 || template.steps.length > 12) {
      throw new Error('模板字段无效');
    }
    for (const step of template.steps) {
      if (typeof step !== 'string' || !step.trim() || step.length > 80) {
        throw new Error('模板子步骤无效');
      }
    }
  }

  private async fetchCatalog(): Promise<string> {
    const request = http.createHttp();
    try {
      const result = await request.request(URL, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 6000,
        readTimeout: 6000
      });
      if (result.responseCode !== 200 || typeof result.result !== 'string' || result.result.length > 65536) {
        throw new Error('无法读取在线模板');
      }
      return result.result;
    } finally {
      request.destroy();
    }
  }

  async load(): Promise<CatalogResult> {
    let cache: preferences.Preferences | undefined;
    try {
      cache = await preferences.getPreferences(this.context, { name: 'template_cache' });
    } catch (error) {
      // 在线和随包模板仍可读取。
    }
    try {
      const raw = await this.fetchCatalog();
      const catalog = this.parse(raw);
      let message = '';
      if (cache) {
        try {
          await cache.put(CACHE, raw);
          await cache.flush();
        } catch (error) {
          message = '在线模板已加载，离线缓存保存失败。';
        }
      }
      return { catalog, source: '在线模板', message };
    } catch (error) {
      if (cache) {
        try {
          const saved = await cache.get(CACHE, '');
          if (typeof saved === 'string' && saved) {
            return { catalog: this.parse(saved), source: '离线缓存', message: '在线模板暂不可用，当前显示上次下载的版本。' };
          }
        } catch (cacheError) {
          // 缓存不可用时继续读取随包模板。
        }
      }
      const data = await this.context.resourceManager.getRawFileContent('catalog.json');
      const raw = util.TextDecoder.create('utf-8').decodeWithStream(data);
      return { catalog: this.parse(raw), source: '内置模板', message: '在线模板暂不可用，当前显示内置版本。' };
    }
  }
}
