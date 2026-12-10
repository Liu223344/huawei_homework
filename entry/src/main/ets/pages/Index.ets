import { common } from '@kit.AbilityKit';
import { HomeworkRepository } from '../data/HomeworkRepository';
import {
  Homework, HomeworkGroup, HomeworkTemplate, Step, doneCount, formatDue, groupHomework, newHomework
} from '../model/Homework';
import { PhotoService } from '../service/PhotoService';
import { TemplateService } from '../service/TemplateService';
import { Details } from './Details';
import { Editor } from './Editor';
import { Templates } from './Templates';
import { ACCENT, ALERT, CARD, INK, LINE, MUTED, PAPER, SOFT } from './Theme';

@Entry
@Component
struct Index {
  @State private tasks: Homework[] = [];
  @State private archived: boolean = false;
  @State private course: string = '';
  @State private now: number = Date.now();
  @State private busy: boolean = false;
  @State private loading: boolean = true;
  @State private loadError: string = '';
  private path: NavPathStack = new NavPathStack();
  private repository?: HomeworkRepository;
  private templates?: TemplateService;
  private photos?: PhotoService;
  private timer: number = -1;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.repository = new HomeworkRepository(context);
    this.templates = new TemplateService(context);
    this.photos = new PhotoService(context);
    this.refresh();
    this.timer = setInterval(() => this.now = Date.now(), 15000);
  }

  aboutToDisappear(): void {
    clearInterval(this.timer);
  }

  onPageShow(): void {
    this.now = Date.now();
  }

  private async refresh(): Promise<void> {
    this.loadError = '';
    try {
      if (this.repository) {
        this.tasks = await this.repository.list();
        if (this.course && !this.courses().includes(this.course)) {
          this.course = '';
        }
        this.now = Date.now();
      }
    } catch (error) {
      this.loadError = '无法读取待办，请重试。';
    } finally {
      this.loading = false;
    }
  }

  private courses(): string[] {
    return Array.from(new Set(this.tasks.map((task: Homework) => task.course).filter((course: string) => !!course)))
      .sort();
  }

  private getTask(id: number): Homework {
    return this.tasks.find((task: Homework) => task.id === id) ?? newHomework();
  }

  private editTemplate(template: HomeworkTemplate): void {
    const draft = newHomework();
    draft.title = template.title;
    draft.steps = template.steps.map((text: string, index: number): Step => ({ id: -index - 1, text, done: false }));
    this.path.pushPathByName('edit', draft);
  }

  private async save(task: Homework): Promise<boolean> {
    if (!this.repository || this.busy) {
      return false;
    }
    this.busy = true;
    try {
      const oldPhoto = this.getTask(task.id).photo;
      await this.repository.save(task);
      if (oldPhoto !== task.photo) {
        await this.photos?.remove(oldPhoto);
      }
      await this.refresh();
      this.toast('已保存');
      return true;
    } catch (error) {
      return false;
    } finally {
      this.busy = false;
    }
  }

  private toast(message: string): void {
    this.getUIContext().getPromptAction().showToast({ message });
  }

  private async toggleStep(step: Step): Promise<void> {
    if (!this.repository || this.busy) {
      return;
    }
    this.busy = true;
    try {
      await this.repository.setStepDone(step.id, !step.done);
      await this.refresh();
    } catch (error) {
      this.toast('更新子步骤失败，请重试。');
    } finally {
      this.busy = false;
    }
  }

  private async toggleComplete(id: number): Promise<void> {
    if (!this.repository || this.busy) {
      return;
    }
    this.busy = true;
    const completed = this.getTask(id).completedAt > 0;
    try {
      await this.repository.setCompleted(id, !completed);
      await this.refresh();
      this.toast(completed ? '已恢复待办' : '已归入已完成');
    } catch (error) {
      this.toast('更新作业状态失败，请重试。');
    } finally {
      this.busy = false;
    }
  }

  private async remove(id: number): Promise<void> {
    if (!this.repository || this.busy) {
      return;
    }
    this.busy = true;
    try {
      const oldPhoto = this.getTask(id).photo;
      await this.repository.remove(id);
      await this.photos?.remove(oldPhoto);
      this.path.pop();
      await this.refresh();
      this.toast('已删除');
    } catch (error) {
      this.toast('删除失败，请重试。');
    } finally {
      this.busy = false;
    }
  }

  @Builder
  destination(name: string, parameter: Object) {
    if (name === 'detail') {
      Details({
        task: this.getTask(parameter as number), busy: this.busy,
        photoSource: this.photos?.imageSource(this.getTask(parameter as number).photo) || '',
        onEdit: () => this.path.pushPathByName('edit', this.getTask(parameter as number)),
        onToggleStep: (step: Step) => { this.toggleStep(step); },
        onToggleComplete: () => { this.toggleComplete(parameter as number); },
        onDelete: () => { this.remove(parameter as number); }
      })
    } else if (name === 'edit') {
      Editor({
        initial: parameter as Homework, photos: this.photos,
        onSave: (task: Homework): Promise<boolean> => this.save(task),
        onLeave: () => { this.path.pop(); }
      })
    } else if (name === 'templates' && this.templates) {
      Templates({ service: this.templates, onSelect: (template: HomeworkTemplate) => this.editTemplate(template) })
    }
  }

  @Builder
  tab(label: string, archived: boolean) {
    Button(label, { type: ButtonType.Capsule })
      .fontSize(14).fontWeight(FontWeight.Medium).height(36).padding({ left: 16, right: 16 })
      .backgroundColor(this.archived === archived ? ACCENT : CARD)
      .fontColor(this.archived === archived ? Color.White : ACCENT)
      .onClick(() => this.archived = archived)
  }

  @Builder
  courseChip(label: string, course: string) {
    Button(label, { type: ButtonType.Capsule }).fontSize(13).height(34)
      .backgroundColor(this.course === course ? SOFT : CARD).fontColor(ACCENT)
      .onClick(() => this.course = course)
  }

  @Builder
  taskCard(task: Homework) {
    Row({ space: 12 }) {
      Column({ space: 6 }) {
        if (task.course) {
          Text(task.course).fontSize(12).fontColor(ACCENT).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        Text(task.title).fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(formatDue(task.dueAt)).fontSize(13)
          .fontColor(task.dueAt > 0 && task.dueAt < this.now && !task.completedAt ? ALERT : MUTED)
        if (task.steps.length > 0) {
          Row({ space: 8 }) {
            Progress({ value: doneCount(task), total: task.steps.length, type: ProgressType.Linear })
              .color(ACCENT).width(56)
            Text(doneCount(task) + '/' + task.steps.length + ' 步').fontSize(12).fontColor(MUTED)
          }
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (task.priority) {
        Text('优先').fontSize(12).fontColor(ALERT).padding({ left: 9, right: 9, top: 5, bottom: 5 })
          .backgroundColor('#F8E9E4').borderRadius(12)
      }
      Text('›').fontSize(23).fontColor(MUTED)
    }.width('100%').padding(15).backgroundColor(CARD).borderRadius(16)
    .onClick(() => this.path.pushPathByName('detail', task.id))
  }

  build() {
    Navigation(this.path) {
      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 10 }) {
            Text('校园作业待办').fontSize(30).fontWeight(FontWeight.Bold).fontColor(Color.White)
            Text(this.tasks.filter((task: Homework) => !task.completedAt).length + ' 项待完成 · ' +
              this.tasks.filter((task: Homework) => task.completedAt > 0).length + ' 项已完成')
              .fontSize(15).fontColor('#DCECE2')
            Row({ space: 8 }) {
              Button('＋ 新建作业', { type: ButtonType.Capsule }).fontColor(ACCENT).backgroundColor(Color.White)
                .onClick(() => this.path.pushPathByName('edit', newHomework()))
              Button('模板库', { type: ButtonType.Capsule }).fontColor(Color.White).backgroundColor('#3A645D')
                .onClick(() => this.path.pushPathByName('templates', 0))
            }.margin({ top: 4 })
          }.width('100%').alignItems(HorizontalAlign.Start).padding(18).backgroundColor(ACCENT).borderRadius(22)
          Row({ space: 8 }) {
            this.tab('待完成', false)
            this.tab('已完成', true)
          }.width('100%')
          if (this.courses().length > 0) {
            Scroll() {
              Row({ space: 8 }) {
                this.courseChip('全部课程', '')
                ForEach(this.courses(), (course: string) => {
                  this.courseChip(course, course)
                }, (course: string) => course)
              }
            }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
          }
          if (this.loadError) {
            Text(this.loadError).fontColor(ALERT)
            Button('重试').fontColor(ACCENT).backgroundColor(SOFT).onClick(() => { this.refresh(); })
          } else if (this.loading) {
            Text('正在读取待办…').fontColor(MUTED).padding(14)
          } else if (groupHomework(this.tasks, this.now, this.archived, this.course).length === 0) {
            Column({ space: 8 }) {
              Text(this.archived ? '还没有完成记录' : '这里还没有待办')
                .fontSize(19).fontWeight(FontWeight.Bold).fontColor(INK)
              if (!this.archived && !this.course) {
                Text('新建一项作业，或从模板拆分步骤。').fontSize(14).fontColor(MUTED)
              }
            }.width('100%').padding(24).borderRadius(18).border({ width: 1, color: LINE }).backgroundColor(CARD)
          } else {
            ForEach(groupHomework(this.tasks, this.now, this.archived, this.course), (group: HomeworkGroup) => {
              Column({ space: 8 }) {
                Text(group.label + ' · ' + group.tasks.length).fontSize(15).fontWeight(FontWeight.Bold)
                  .fontColor(group.label === '已逾期' ? ALERT : MUTED)
                ForEach(group.tasks, (task: Homework) => {
                  this.taskCard(task)
                }, (task: Homework) => JSON.stringify(task))
              }.width('100%').alignItems(HorizontalAlign.Start)
            }, (group: HomeworkGroup) => JSON.stringify(group))
          }
        }.width('100%').constraintSize({ maxWidth: 680 }).padding({ left: 18, right: 18, top: 12, bottom: 24 })
      }.width('100%').height('100%').align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor(PAPER)
    .mode(NavigationMode.Stack).hideTitleBar(true).navDestination(this.destination)
  }
}
