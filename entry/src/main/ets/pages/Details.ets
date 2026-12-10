import { Homework, Step, doneCount, formatDue, newHomework } from '../model/Homework';
import { ACCENT, ALERT, CARD, INK, LINE, MUTED, PAPER, SOFT } from './Theme';

@Component
export struct Details {
  @Prop task: Homework = newHomework();
  @Prop busy: boolean = false;
  @Prop photoSource: string = '';
  onEdit: () => void = () => {};
  onToggleStep: (step: Step) => void = (_step: Step) => {};
  onToggleComplete: () => void = () => {};
  onDelete: () => void = () => {};

  private confirmDelete(): void {
    this.getUIContext().showAlertDialog({
      title: '删除这项作业？',
      message: '作业和它的子步骤将一并删除。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '删除', action: () => this.onDelete() }
    });
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          if (!this.task.id) {
            Text('未找到这项作业。').fontSize(17).fontColor(MUTED).padding(16)
          } else {
            Column({ space: 9 }) {
              Text(this.task.course || '未分课程').fontSize(14).fontColor(ACCENT)
              Text(this.task.title).fontSize(27).fontWeight(FontWeight.Bold).fontColor(INK)
              Text((this.task.completedAt ? '已完成' : '待完成') + (this.task.priority ? ' · 高优先级' : ''))
                .fontSize(14).fontColor(ACCENT)
              Text('截止 · ' + formatDue(this.task.dueAt)).fontSize(14).fontColor(MUTED)
              if (this.task.note) {
                Divider().color(LINE)
                Text(this.task.note).fontSize(16).fontColor(INK)
              }
            }.width('100%').alignItems(HorizontalAlign.Start).padding(17).borderRadius(18).backgroundColor(CARD)
            if (this.task.steps.length > 0) {
              Column({ space: 8 }) {
                Row() {
                  Text('子步骤').fontSize(19).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
                  Text(doneCount(this.task) + ' / ' + this.task.steps.length).fontSize(14).fontColor(MUTED)
                }.width('100%')
                Progress({ value: doneCount(this.task), total: this.task.steps.length, type: ProgressType.Linear })
                  .color(ACCENT).width('100%')
                ForEach(this.task.steps, (step: Step) => {
                  Row({ space: 5 }) {
                    Checkbox({ name: step.id.toString(), group: 'steps' }).select(step.done)
                      .selectedColor(ACCENT).enabled(!this.busy && !this.task.completedAt)
                      .accessibilityText(step.text)
                      .onChange((checked: boolean) => {
                        if (checked !== step.done) {
                          this.onToggleStep(step);
                        }
                      })
                    Text(step.text).fontSize(15).fontColor(step.done ? MUTED : INK).layoutWeight(1)
                      .onClick(() => {
                        if (!this.busy && !this.task.completedAt) {
                          this.onToggleStep(step);
                        }
                      })
                  }.width('100%')
                }, (step: Step) => step.id + ':' + step.done)
              }.width('100%').alignItems(HorizontalAlign.Start).padding(17).borderRadius(18).backgroundColor(CARD)
            }
            if (this.photoSource) {
              Column({ space: 8 }) {
                Text('照片附件').fontSize(19).fontWeight(FontWeight.Bold).fontColor(INK)
                Image(this.photoSource).width('100%').height(220).objectFit(ImageFit.Contain)
                  .backgroundColor(PAPER).borderRadius(10).accessibilityText('作业照片附件')
              }.width('100%').alignItems(HorizontalAlign.Start).padding(17).borderRadius(18).backgroundColor(CARD)
            }
            Button(this.task.completedAt ? '恢复待办' : '标记完成').height(48).width('100%')
              .enabled(!this.busy).backgroundColor(ACCENT).onClick(() => this.onToggleComplete())
            Row({ space: 10 }) {
              Button('编辑').layoutWeight(1).fontColor(ACCENT).backgroundColor(SOFT).enabled(!this.busy)
                .onClick(() => this.onEdit())
              Button('删除').layoutWeight(1).fontColor(ALERT).backgroundColor(CARD).enabled(!this.busy)
                .onClick(() => this.confirmDelete())
            }.width('100%')
          }
        }.width('100%').constraintSize({ maxWidth: 680 }).padding({ left: 18, right: 18, top: 10, bottom: 24 })
      }.width('100%').height('100%').align(Alignment.Top)
    }.title('作业详情').backgroundColor(PAPER)
  }
}
