import { common } from '@kit.AbilityKit';
import { relationalStore as rdb } from '@kit.ArkData';
import { Homework, Step } from '../model/Homework';

const TASKS = 'homework';
const STEPS = 'homework_step';
const PHOTOS = 'homework_photo';

export class HomeworkRepository {
  private storePromise?: Promise<rdb.RdbStore>;

  private context: common.UIAbilityContext;

  constructor(context: common.UIAbilityContext) {
    this.context = context;
  }

  private async store(): Promise<rdb.RdbStore> {
    if (!this.storePromise) {
      this.storePromise = this.open();
    }
    try {
      return await this.storePromise;
    } catch (error) {
      this.storePromise = undefined;
      throw new Error('无法打开作业数据库');
    }
  }

  private async open(): Promise<rdb.RdbStore> {
    const store = await rdb.getRdbStore(this.context, { name: 'homework.db', securityLevel: rdb.SecurityLevel.S1 });
    await store.executeSql('CREATE TABLE IF NOT EXISTS homework (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, course TEXT NOT NULL, note TEXT NOT NULL,' +
      'due_at INTEGER NOT NULL, priority INTEGER NOT NULL, completed_at INTEGER NOT NULL)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS homework_step (' +
      'id INTEGER PRIMARY KEY AUTOINCREMENT, homework_id INTEGER NOT NULL, position INTEGER NOT NULL,' +
      'text TEXT NOT NULL, done INTEGER NOT NULL)');
    await store.executeSql('CREATE INDEX IF NOT EXISTS step_parent ON homework_step(homework_id, position)');
    await store.executeSql('CREATE TABLE IF NOT EXISTS homework_photo (' +
      'homework_id INTEGER PRIMARY KEY, filename TEXT NOT NULL)');
    return store;
  }

  async list(): Promise<Homework[]> {
    const store = await this.store();
    const tasks = new Map<number, Homework>();
    const rows = await store.querySql(
      'SELECT h.id, h.title, h.course, h.note, h.due_at, h.priority, h.completed_at, COALESCE(p.filename, \'\') ' +
      'FROM homework h LEFT JOIN homework_photo p ON h.id = p.homework_id');
    try {
      while (rows.goToNextRow()) {
        const id = rows.getLong(0);
        tasks.set(id, {
          id, title: rows.getString(1), course: rows.getString(2), note: rows.getString(3),
          dueAt: rows.getLong(4), priority: rows.getLong(5), completedAt: rows.getLong(6), steps: [], photo: rows.getString(7)
        });
      }
    } finally {
      rows.close();
    }
    const steps = await store.querySql('SELECT id, homework_id, text, done FROM homework_step ORDER BY position');
    try {
      while (steps.goToNextRow()) {
        const task = tasks.get(steps.getLong(1));
        task?.steps.push({ id: steps.getLong(0), text: steps.getString(2), done: steps.getLong(3) === 1 });
      }
    } finally {
      steps.close();
    }
    return Array.from(tasks.values());
  }

  async save(task: Homework): Promise<number> {
    const store = await this.store();
    const transaction = await store.createTransaction();
    try {
      const values: rdb.ValuesBucket = {
        title: task.title.trim(), course: task.course.trim(), note: task.note.trim(),
        due_at: task.dueAt, priority: task.priority, completed_at: task.completedAt
      };
      let id = task.id;
      if (id === 0) {
        id = await transaction.insert(TASKS, values);
      } else {
        const changed = await transaction.update(values, new rdb.RdbPredicates(TASKS).equalTo('id', id));
        if (changed !== 1) {
          throw new Error('作业已被删除');
        }
        await transaction.delete(new rdb.RdbPredicates(STEPS).equalTo('homework_id', id));
      }
      const steps = task.steps.filter((step: Step) => step.text.trim().length > 0);
      for (let position = 0; position < steps.length; position++) {
        const step = steps[position];
        await transaction.insert(STEPS, {
          homework_id: id, position, text: step.text.trim(), done: step.done ? 1 : 0
        });
      }
      await transaction.delete(new rdb.RdbPredicates(PHOTOS).equalTo('homework_id', id));
      if (task.photo) {
        await transaction.insert(PHOTOS, { homework_id: id, filename: task.photo });
      }
      await transaction.commit();
      return id;
    } catch (error) {
      await transaction.rollback();
      throw new Error('保存作业失败');
    }
  }

  async setStepDone(id: number, done: boolean): Promise<void> {
    const store = await this.store();
    const count = await store.update({ done: done ? 1 : 0 }, new rdb.RdbPredicates(STEPS).equalTo('id', id));
    if (count !== 1) {
      throw new Error('找不到这个子步骤');
    }
  }

  async setCompleted(id: number, completed: boolean): Promise<void> {
    const store = await this.store();
    const count = await store.update({ completed_at: completed ? Date.now() : 0 },
      new rdb.RdbPredicates(TASKS).equalTo('id', id));
    if (count !== 1) {
      throw new Error('找不到这项作业');
    }
  }

  async remove(id: number): Promise<void> {
    const store = await this.store();
    const transaction = await store.createTransaction();
    try {
      await transaction.delete(new rdb.RdbPredicates(STEPS).equalTo('homework_id', id));
      await transaction.delete(new rdb.RdbPredicates(PHOTOS).equalTo('homework_id', id));
      await transaction.delete(new rdb.RdbPredicates(TASKS).equalTo('id', id));
      await transaction.commit();
    } catch (error) {
      await transaction.rollback();
      throw new Error('删除作业失败');
    }
  }
}
