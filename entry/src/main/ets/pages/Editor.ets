import { PhotoService } from '../service/PhotoService';
import { Homework, Step, formatDue, newHomework } from '../model/Homework';
import { ACCENT, ALERT, CARD, INK, MUTED, PAPER, SOFT } from './Theme';

@Component
export struct Editor {
  initial: Homework = newHomework();
  photos?: PhotoService;
  onSave: (task: Homework) => Promise<boolean> = async (_task: Homework) => false;
  onLeave: () => void = () => {};
  @State private title: string = '';
  @State private course: string = '';
  @State private note: string = '';
  @State private dueAt: number = 0;
  @State private high: boolean = false;
  @State private steps: Step[] = [];
  @State private error: string = '';
  @State private saving: boolean = false;
  @State private photo: string = '';
  @State private selectedUri: string = '';
  @State private picking: boolean = false;
  @State private photoError: string = '';
  private committed: boolean = false;
  private snapshot: string = '';
  private nextId: number = -1;

  aboutToAppear(): void {
    this.title = this.initial.title;
    this.course = this.initial.course;
    this.note = this.initial.note;
    this.dueAt = this.initial.dueAt;
    this.photo = this.initial.photo;
    this.high = this.initial.priority > 0;
    this.steps = this.initial.steps.map((step: Step): Step => ({ id: step.id, text: step.text, done: step.done }));
    this.snapshot = JSON.stringify(this.draft());
    this.nextId = Math.min(-1, ...this.steps.map((step: Step) => step.id - 1));
  }

  aboutToDisappear(): void {
    if (!this.committed && this.photo !== this.initial.photo) {
      this.photos?.remove(this.photo);
    }
  }

  private async setPhoto(name: string): Promise<void> {
    const previous = this.photo;
    this.photo = name;
    if (previous !== this.initial.photo && previous !== name) {
      await this.photos?.remove(previous);
    }
  }

  private async addPhoto(source: string): Promise<void> {
    if (!this.photos || this.picking || this.saving) {
      return;
    }
    this.picking = true;
    this.photoError = '';
    try {
      if (source === 'gallery') {
        this.selectedUri = await this.photos.chooseFromGallery();
        return;
      }
      const name = source === 'camera' ? await this.photos.takePhoto()
        : await this.photos.importFromGallery(this.selectedUri);
      if (name) {
        await this.setPhoto(name);
        this.selectedUri = '';
      }
    } catch (error) {
      const message = (error as Error).message;
      this.photoError = message?.includes('12 MB') ? message
        : source === 'camera' ? '相机暂不可用，可尝试从相册添加。' : '无法添加这张照片，请重新选择。';
      this.selectedUri = '';
    } finally {
      this.picking = false;
    }
  }

  private draft(): Homework {
    return {
      id: this.initial.id, title: this.title, course: this.course, note: this.note,
      dueAt: this.dueAt, priority: this.high ? 1 : 0,
      completedAt: this.initial.completedAt, steps: this.steps, photo: this.photo
    };
  }

  private requestBack(): boolean {
    if (this.saving || this.picking) {
      return true;
    }
    if (this.selectedUri || this.snapshot !== JSON.stringify(this.draft())) {
      this.getUIContext().showAlertDialog({
        title: '放弃本次修改？',
        message: '离开后，未保存的改动将丢失。',
        primaryButton: { value: '继续编辑', action: () => {} },
        secondaryButton: { value: '放弃修改', action: () => this.onLeave() }
      });
      return true;
    }
    return false;
  }

  private chooseDate(): void {
    const selected = this.dueAt ? new Date(this.dueAt) : new Date();
    this.getUIContext().showDatePickerDialog({
      selected,
      onDateAccept: (date: Date) => {
        date.setHours(this.dueAt ? selected.getHours() : 23, this.dueAt ? selected.getMinutes() : 59, 0, 0);
        this.dueAt = date.getTime();
      }
    });
  }

  private chooseTime(): void {
    this.getUIContext().showTimePickerDialog({
      selected: new Date(this.dueAt),
      useMilitaryTime: true,
      onAccept: (time: TimePickerResult) => {
        const date = new Date(this.dueAt);
        date.setHours(time.hour, time.minute, 0, 0);
        this.dueAt = date.getTime();
      }
    });
  }

  private updateStep(id: number, value: string): void {
    this.steps = this.steps.map((step: Step) => step.id === id
      ? { id: step.id, text: value, done: step.done } : step);
  }

  private async save(): Promise<void> {
    if (this.saving || this.picking) {
      return;
    }
    if (this.title.trim().length === 0) {
      this.error = '请输入作业名称。';
      return;
    }
    this.saving = true;
    this.error = '';
    try {
      if (await this.onSave(this.draft())) {
        this.committed = true;
        this.onLeave();
      } else {
        this.error = '保存失败，请重试。';
      }
    } finally {
      this.saving = false;
    }
  }

  @Builder
  photoCard() {
    Column({ space: 10 }) {
      Text('照片附件').fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK)
      if (this.photo) {
        Image(this.photos?.imageSource(this.photo) || '').width('100%').height(155).objectFit(ImageFit.Contain)
          .backgroundColor(PAPER).borderRadius(10).accessibilityText('已添加的照片')
      }
      Row({ space: 8 }) {
        Button('拍照').fontColor(ACCENT).backgroundColor(SOFT).enabled(!this.picking && !this.saving)
          .onClick(() => { this.addPhoto('camera'); })
        Button('从相册选图').fontColor(ACCENT).backgroundColor(SOFT).enabled(!this.picking && !this.saving)
          .onClick(() => { this.addPhoto('gallery'); })
        if (this.photo) {
          Button('移除照片').fontColor(ALERT).backgroundColor(PAPER).enabled(!this.picking && !this.saving)
            .onClick(() => { this.setPhoto(''); })
        }
      }
      if (this.selectedUri) {
        Row({ space: 8 }) {
          Button('添加所选照片').fontColor(ACCENT).backgroundColor(SOFT).enabled(!this.picking)
            .onClick(() => { this.addPhoto('selected'); })
          Button('取消选图').fontColor(MUTED).backgroundColor(PAPER).enabled(!this.picking)
            .onClick(() => this.selectedUri = '')
        }
      }
      if (this.photoError) {
        Text(this.photoError).fontSize(14).fontColor(ALERT)
      }
    }.alignItems(HorizontalAlign.Start).width('100%').padding(16).borderRadius(18).backgroundColor(CARD)
  }

  build() {
    NavDestination() {
      Column() {
        Scroll() {
          Column({ space: 14 }) {
            Column({ space: 10 }) {
              Text('作业信息').fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK)
              TextInput({ placeholder: '作业名称（必填）', text: this.title })
                .maxLength(60).backgroundColor(PAPER).onChange((value: string) => {
                  this.title = value;
                  this.error = '';
                })
              TextInput({ placeholder: '课程，例如移动互联网开发', text: this.course })
                .maxLength(30).backgroundColor(PAPER).onChange((value: string) => this.course = value)
              TextArea({ placeholder: '备注、提交方式或要求', text: this.note })
                .maxLength(300).height(90).backgroundColor(PAPER).onChange((value: string) => this.note = value)
              Row({ space: 8 }) {
                Text('高优先级').fontSize(15).fontColor(INK).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.high }).selectedColor(ACCENT)
                  .onChange((value: boolean) => this.high = value)
                  .accessibilityText('高优先级')
              }.width('100%')
            }.alignItems(HorizontalAlign.Start).width('100%').padding(16).borderRadius(18).backgroundColor(CARD)
            this.photoCard()
            Column({ space: 10 }) {
              Text('截止时间').fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK)
              Text(formatDue(this.dueAt)).fontSize(15).fontColor(MUTED)
              Row({ space: 8 }) {
                Button('选日期', { type: ButtonType.Capsule }).fontColor(ACCENT).backgroundColor(SOFT)
                  .onClick(() => this.chooseDate())
                if (this.dueAt > 0) {
                  Button('改时间', { type: ButtonType.Capsule }).fontColor(ACCENT).backgroundColor(SOFT)
                    .onClick(() => this.chooseTime())
                  Button('清除', { type: ButtonType.Capsule }).fontColor(MUTED).backgroundColor(PAPER)
                    .onClick(() => this.dueAt = 0)
                }
              }
            }.alignItems(HorizontalAlign.Start).width('100%').padding(16).borderRadius(18).backgroundColor(CARD)
            Column({ space: 10 }) {
              Text('子步骤').fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK)
              ForEach(this.steps, (step: Step) => {
                Row({ space: 8 }) {
                  TextInput({ placeholder: '输入一个步骤', text: step.text })
                    .maxLength(80).backgroundColor(PAPER).layoutWeight(1)
                    .onChange((value: string) => this.updateStep(step.id, value))
                  Button('移除', { type: ButtonType.Capsule }).fontColor(ALERT).backgroundColor(PAPER)
                    .accessibilityText('移除子步骤 ' + step.text)
                    .onClick(() => this.steps = this.steps.filter((item: Step) => item.id !== step.id))
                }.width('100%')
              }, (step: Step) => step.id.toString())
              if (this.steps.length < 12) {
                Button('＋ 添加步骤', { type: ButtonType.Capsule }).fontColor(ACCENT).backgroundColor(SOFT)
                  .onClick(() => {
                    this.steps = [...this.steps, { id: this.nextId--, text: '', done: false }];
                  })
              }
            }.alignItems(HorizontalAlign.Start).width('100%').padding(16).borderRadius(18).backgroundColor(CARD)
          }.width('100%').constraintSize({ maxWidth: 680 }).padding({ left: 18, right: 18, top: 10, bottom: 24 })
        }.width('100%').layoutWeight(1).align(Alignment.Top)
        Column({ space: 6 }) {
          if (this.error) {
            Text(this.error).fontColor(ALERT).width('100%')
          }
          Button(this.saving ? '正在保存…' : '保存作业')
            .backgroundColor(ACCENT).height(48).width('100%').enabled(!this.saving && !this.picking && !this.selectedUri)
            .onClick(() => { this.save(); })
        }.width('100%').constraintSize({ maxWidth: 680 })
          .padding({ left: 18, right: 18, top: 8, bottom: 10 })
      }.width('100%').height('100%')
    }
    .title(this.initial.id ? '编辑作业' : '新增作业')
    .backgroundColor(PAPER)
    .onBackPressed(() => this.requestBack())
  }
}
