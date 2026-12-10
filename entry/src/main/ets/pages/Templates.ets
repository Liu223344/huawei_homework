import { HomeworkTemplate } from '../model/Homework';
import { TemplateService, CatalogResult } from '../service/TemplateService';
import { ACCENT, CARD, INK, MUTED, PAPER, SOFT } from './Theme';

@Component
export struct Templates {
  service?: TemplateService;
  onSelect: (template: HomeworkTemplate) => void = (_template: HomeworkTemplate) => {};
  @State private loading: boolean = false;
  @State private result: CatalogResult | undefined = undefined;
  @State private error: string = '';

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    if (this.loading) {
      return;
    }
    this.loading = true;
    this.error = '';
    try {
      if (this.service) {
        this.result = await this.service.load();
      }
    } catch (error) {
      this.error = '暂时无法读取模板。';
    } finally {
      this.loading = false;
    }
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          Row({ space: 12 }) {
            Column({ space: 4 }) {
              Text(this.result ? this.result.source + ' · 版本 ' + this.result.catalog.version : '作业模板')
                .fontSize(16).fontWeight(FontWeight.Bold).fontColor(ACCENT)
              if (this.error || this.loading || this.result?.message) {
                Text(this.error || (this.loading ? '正在加载…' : this.result?.message || ''))
                  .fontSize(13).fontColor(MUTED)
              }
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            Button(this.error || this.result?.source !== '在线模板' ? '重试' : '刷新')
              .fontColor(ACCENT).backgroundColor(CARD).enabled(!this.loading)
              .onClick(() => { this.load(); })
          }.width('100%').padding(14).borderRadius(16).backgroundColor(SOFT)
          if (this.result) {
            ForEach(this.result.catalog.templates, (template: HomeworkTemplate) => {
              Column({ space: 9 }) {
                Text(template.title).fontSize(21).fontWeight(FontWeight.Bold).fontColor(INK)
                Text(template.description).fontSize(14).fontColor(MUTED)
                ForEach(template.steps, (step: string, index: number) => {
                  Text((index + 1).toString() + '  ' + step).fontSize(14).fontColor(INK)
                }, (step: string, index: number) => index.toString() + step)
                Button('套用模板').fontColor(ACCENT).backgroundColor(SOFT)
                  .accessibilityText('套用' + template.title + '模板')
                  .onClick(() => this.onSelect(template))
              }.width('100%').alignItems(HorizontalAlign.Start).padding(17).borderRadius(18).backgroundColor(CARD)
            }, (template: HomeworkTemplate) => JSON.stringify(template))
          }
        }.width('100%').constraintSize({ maxWidth: 680 }).padding({ left: 18, right: 18, top: 10, bottom: 24 })
      }.width('100%').height('100%').align(Alignment.Top)
    }.title('作业模板库').backgroundColor(PAPER)
  }
}
